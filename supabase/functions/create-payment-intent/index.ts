// POST /functions/v1/create-payment-intent
// Body: { "purpose": "subscription", "plan_id": 2 }
//    or { "purpose": "booking", "booking_id": "<uuid>" }
//
// The amount is ALWAYS read from the database, never from the app.
// Returns the PaymentIntent client secret used by the Stripe PaymentSheet.

import {
  corsHeaders,
  CURRENCY,
  errorResponse,
  HttpError,
  json,
  requireUser,
  stripe,
  supabaseAdmin,
} from '../_shared/stripe.ts';

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }

  try {
    const user = await requireUser(req);
    const body = await req.json().catch(() => ({}));
    const purpose = body.purpose as string | undefined;

    // Only active member accounts can pay.
    const { data: profile } = await supabaseAdmin
      .from('profiles')
      .select('full_name, account_status')
      .eq('id', user.id)
      .single();
    if (!profile || profile.account_status !== 'active') {
      throw new HttpError(403, 'Your member account is not active.');
    }

    let amount: number;
    let description: string;
    const metadata: Record<string, string> = {
      user_id: user.id,
      purpose: purpose ?? '',
    };

    if (purpose === 'subscription') {
      const planId = Number(body.plan_id);
      const { data: plan } = await supabaseAdmin
        .from('membership_plans')
        .select('id, plan_name, price, is_active')
        .eq('id', planId)
        .maybeSingle();

      if (!plan || !plan.is_active) {
        throw new HttpError(404, 'This membership plan is not available.');
      }

      amount = Number(plan.price);
      description = `${plan.plan_name} Membership`;
      metadata.plan_id = String(plan.id);
    } else if (purpose === 'booking') {
      const bookingId = String(body.booking_id ?? '');
      const { data: booking } = await supabaseAdmin
        .from('bookings')
        .select('id, user_id, status, price, facilities(name)')
        .eq('id', bookingId)
        .maybeSingle();

      if (!booking || booking.user_id !== user.id) {
        throw new HttpError(404, 'Booking not found.');
      }
      if (booking.status !== 'pending') {
        throw new HttpError(409, 'This booking is not waiting for payment.');
      }

      const { count } = await supabaseAdmin
        .from('payments')
        .select('id', { count: 'exact', head: true })
        .eq('booking_id', bookingId)
        .eq('status', 'paid');
      if ((count ?? 0) > 0) {
        throw new HttpError(409, 'This booking is already paid.');
      }

      amount = Number(booking.price);
      // deno-lint-ignore no-explicit-any
      const facilityName = (booking.facilities as any)?.name ?? 'Facility';
      description = `${facilityName} Booking`;
      metadata.booking_id = booking.id;
    } else {
      throw new HttpError(400, 'Invalid payment purpose.');
    }

    const amountInCents = Math.round(amount * 100);
    if (amountInCents < 50) {
      throw new HttpError(400, 'Amount is too small to charge.');
    }

    const paymentIntent = await stripe.paymentIntents.create({
      amount: amountInCents,
      currency: CURRENCY,
      description,
      metadata,
      // Cards only (no redirect-based methods that need a return URL).
      payment_method_types: ['card'],
    });

    return json({
      payment_intent_id: paymentIntent.id,
      client_secret: paymentIntent.client_secret,
      amount,
      currency: CURRENCY,
      description,
    });
  } catch (error) {
    return errorResponse(error);
  }
});