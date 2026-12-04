import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_stripe/flutter_stripe.dart';

import '../domain/rental_repository.dart';

/// Hoja de pago de Stripe (HU-14). La tarjeta la captura el SDK de Stripe y
/// nunca pasa por la app ni por el backend; el cobro se confirma por webhook.
class StripeCardSheet {
  const StripeCardSheet();

  /// Abre la hoja con el PaymentIntent. Lanza [PaymentCancelled] si el
  /// Rentador la cierra y [PaymentFailed] si Stripe rechaza la tarjeta.
  Future<void> collect({
    required String publishableKey,
    required String clientSecret,
  }) async {
    try {
      // No se lee Stripe.publishableKey: el getter lanza StripeConfigException
      // mientras no se ha asignado, y la hoja nunca llegaba a abrirse. El setter
      // ya ignora la misma llave, así que se asigna siempre.
      Stripe.publishableKey = publishableKey;
      await Stripe.instance.applySettings();
      await Stripe.instance.initPaymentSheet(
        paymentSheetParameters: SetupPaymentSheetParameters(
          paymentIntentClientSecret: clientSecret,
          merchantDisplayName: 'SRUU',
          style: ThemeMode.system,
        ),
      );
      await Stripe.instance.presentPaymentSheet();
    } on StripeException catch (e) {
      if (e.error.code == FailureCode.Canceled) {
        throw const PaymentCancelled();
      }
      throw const PaymentFailed();
    } on StripeConfigException {
      throw const PaymentFailed();
    } on PlatformException {
      // El SDK nativo no pudo iniciar la hoja (configuración o red).
      throw const PaymentFailed();
    }
  }
}
