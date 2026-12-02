// POST /functions/v1/finalize-payment
// Body: { "payment_intent_id": "pi_..." }
//
// Called by the app right after the PaymentSheet succeeds.
// The PaymentIntent is re-read from Stripe (the app is never trusted),
// then recorded in the database. The stripe-webhook does the same thing
// as a backup, and the database function makes sure it only happens once.

import {
  corsHeaders,
  errorResponse,
  finalizePaymentIntent,
  HttpError,
  json,
  requireUser,
  stripe,
} from '../_shared/stripe.ts';

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }

  try {
    const user = await requireUser(req);
    const body = await req.json().catch(() => ({}));
    const paymentIntentId = String(body.payment_intent_id ?? '');

    if (!paymentIntentId.startsWith('pi_')) {
      throw new HttpError(400, 'Invalid payment reference.');
    }

    const paymentIntent = await stripe.paymentIntents.retrieve(paymentIntentId);

    if (paymentIntent.metadata?.user_id !== user.id) {
      throw new HttpError(403, 'This payment belongs to another member.');
    }

    if (paymentIntent.status === 'processing') {
      return json({ status: 'processing' }, 202);
    }

    const result = await finalizePaymentIntent(paymentIntent);
    return json({ status: 'paid', ...result });
  } catch (error) {
    return errorResponse(error);
  }
});
