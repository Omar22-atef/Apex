// POST /functions/v1/stripe-webhook   (called by Stripe, not by the app)
//
// Backup path: if the app closes before calling finalize-payment,
// Stripe still tells us the payment succeeded and we record it here.
//
// Deploy WITHOUT JWT verification (Stripe has no Supabase token):
//   supabase functions deploy stripe-webhook --no-verify-jwt
// Stripe Dashboard → Developers → Webhooks → Add endpoint:
//   URL:    https://<project-ref>.supabase.co/functions/v1/stripe-webhook
//   Events: payment_intent.succeeded

import Stripe from 'npm:stripe@17';
import {
  finalizePaymentIntent,
  HttpError,
  stripe,
} from '../_shared/stripe.ts';

const cryptoProvider = Stripe.createSubtleCryptoProvider();

Deno.serve(async (req) => {
  const signature = req.headers.get('Stripe-Signature');
  const secret = Deno.env.get('STRIPE_WEBHOOK_SECRET');
  if (!signature || !secret) {
    return new Response('Missing signature', { status: 400 });
  }

  let event: Stripe.Event;
  try {
    const body = await req.text();
    event = await stripe.webhooks.constructEventAsync(
      body,
      signature,
      secret,
      undefined,
      cryptoProvider,
    );
  } catch (e) {
    console.error('Invalid webhook signature', e);
    return new Response('Invalid signature', { status: 400 });
  }

  try {
    if (event.type === 'payment_intent.succeeded') {
      const paymentIntent = event.data.object as Stripe.PaymentIntent;
      await finalizePaymentIntent(paymentIntent);
    }
  } catch (e) {
    // A rejected payment was already refunded inside finalizePaymentIntent.
    // Return 200 so Stripe does not keep retrying a request we handled.
    if (!(e instanceof HttpError)) {
      console.error('Webhook processing failed', e);
      return new Response('Webhook error', { status: 500 });
    }
  }

  return new Response(JSON.stringify({ received: true }), {
    headers: { 'Content-Type': 'application/json' },
  });
});
