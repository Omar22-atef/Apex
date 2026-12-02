// Shared helpers for the Stripe payment Edge Functions.
//
// Required secrets (Supabase Dashboard → Edge Functions → Secrets):
//   STRIPE_SECRET_KEY       sk_test_...
//   STRIPE_WEBHOOK_SECRET   whsec_...   (only for stripe-webhook)
// SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY are provided automatically.

import Stripe from 'npm:stripe@17';
import { createClient, SupabaseClient, User } from 'npm:@supabase/supabase-js@2';

export const CURRENCY = 'usd';

export const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers':
    'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

export const stripe = new Stripe(Deno.env.get('STRIPE_SECRET_KEY') ?? '', {
  httpClient: Stripe.createFetchHttpClient(),
});

/** Service-role client: bypasses RLS. Never expose it to the app. */
export const supabaseAdmin: SupabaseClient = createClient(
  Deno.env.get('SUPABASE_URL') ?? '',
  Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '',
  { auth: { persistSession: false } },
);

export class HttpError extends Error {
  constructor(public status: number, message: string) {
    super(message);
  }
}

export function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, 'Content-Type': 'application/json' },
  });
}

export function errorResponse(error: unknown): Response {
  if (error instanceof HttpError) {
    return json({ error: error.message }, error.status);
  }
  console.error(error);
  return json({ error: 'Something went wrong. Please try again.' }, 500);
}

/** Returns the logged-in member from the request's Authorization header. */
export async function requireUser(req: Request): Promise<User> {
  const token = (req.headers.get('Authorization') ?? '').replace(
    /^Bearer\s+/i,
    '',
  );
  if (!token) throw new HttpError(401, 'Please log in again.');

  const { data, error } = await supabaseAdmin.auth.getUser(token);
  if (error || !data.user) throw new HttpError(401, 'Please log in again.');
  return data.user;
}

export interface FinalizeResult {
  payment_id: string;
  receipt_number: string;
  subscription_id: string | null;
  booking_id: string | null;
  already_processed: boolean;
}

/**
 * Records a SUCCEEDED PaymentIntent in the database
 * (subscription or booking + payment + notification).
 * Safe to call more than once for the same PaymentIntent.
 *
 * If the database rejects it (e.g. the booking was cancelled meanwhile),
 * the customer is refunded in Stripe so nobody pays for nothing.
 */
export async function finalizePaymentIntent(
  paymentIntent: Stripe.PaymentIntent,
): Promise<FinalizeResult> {
  if (paymentIntent.status !== 'succeeded') {
    throw new HttpError(409, 'Payment has not been completed yet.');
  }

  const meta = paymentIntent.metadata ?? {};
  const { data, error } = await supabaseAdmin.rpc('finalize_stripe_payment', {
    p_payment_intent_id: paymentIntent.id,
    p_user_id: meta.user_id,
    p_purpose: meta.purpose,
    p_amount: paymentIntent.amount_received / 100,
    p_plan_id: meta.plan_id ? Number(meta.plan_id) : null,
    p_booking_id: meta.booking_id || null,
  });

  if (error) {
    console.error('finalize_stripe_payment failed', paymentIntent.id, error);

    // Business rule rejected the payment (booking cancelled, price changed,
    // already paid...) -> give the money back.
    const rejected = REJECTION_MESSAGES.some((m) => error.message.includes(m));
    if (rejected) {
      await refundSafely(paymentIntent.id);
      throw new HttpError(409, `${error.message}. Your payment has been refunded.`);
    }

    // Temporary problem (network, database busy): keep the money, the
    // webhook / next retry will record it.
    throw new Error(`finalize_stripe_payment: ${error.message}`);
  }

  const row = (data as FinalizeResult[])[0];
  return row;
}

/** Errors raised by finalize_stripe_payment() that mean "do not keep this money". */
const REJECTION_MESSAGES = [
  'Booking is no longer active',
  'Booking is already paid',
  'Booking not found',
  'Booking belongs to another member',
  'does not match',
  'Membership plan is not available',
  'Member not found',
  'Invalid payment purpose',
];

/** Refunds a PaymentIntent, ignoring "already refunded" errors. */
export async function refundSafely(paymentIntentId: string): Promise<void> {
  try {
    await stripe.refunds.create({ payment_intent: paymentIntentId });
  } catch (e) {
    const code = (e as { code?: string }).code;
    if (code !== 'charge_already_refunded') {
      console.error('Refund failed', paymentIntentId, e);
    }
  }
}
