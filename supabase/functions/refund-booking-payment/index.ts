// POST /functions/v1/refund-booking-payment
// Body: { "booking_id": "<uuid>" }
//
// Called by the app AFTER cancel_my_booking() succeeds.
// The database trigger already marked the payment as `refunded`;
// this function returns the money in Stripe.
// It only works for the member's own, already-cancelled bookings.

import {
  corsHeaders,
  errorResponse,
  HttpError,
  json,
  refundSafely,
  requireUser,
  supabaseAdmin,
} from '../_shared/stripe.ts';

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }

  try {
    const user = await requireUser(req);
    const body = await req.json().catch(() => ({}));
    const bookingId = String(body.booking_id ?? '');

    const { data: booking } = await supabaseAdmin
      .from('bookings')
      .select('id, user_id, status')
      .eq('id', bookingId)
      .maybeSingle();

    if (!booking || booking.user_id !== user.id) {
      throw new HttpError(404, 'Booking not found.');
    }
    if (booking.status !== 'cancelled') {
      throw new HttpError(409, 'Only cancelled bookings can be refunded.');
    }

    const { data: payment } = await supabaseAdmin
      .from('payments')
      .select('id, status, transaction_reference')
      .eq('booking_id', bookingId)
      .in('status', ['paid', 'refunded'])
      .order('created_at', { ascending: false })
      .limit(1)
      .maybeSingle();

    // Nothing was paid for this booking.
    if (!payment?.transaction_reference?.startsWith('pi_')) {
      return json({ refunded: false });
    }

    await refundSafely(payment.transaction_reference);

    if (payment.status === 'paid') {
      await supabaseAdmin
        .from('payments')
        .update({ status: 'refunded' })
        .eq('id', payment.id);
    }

    return json({ refunded: true });
  } catch (error) {
    return errorResponse(error);
  }
});
