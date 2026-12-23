import 'package:flutter/material.dart';

/// Informasi field pertama yang tidak lolos validasi pada sebuah [Form].
class InvalidFormField {
  const InvalidFormField({required this.message, required this.context});

  final String message;
  final BuildContext context;
}

/// Validasi seluruh field di [formKey], lalu kembalikan field pertama yang
/// gagal beserta pesan validasinya (yang sudah menyebut nama field).
InvalidFormField? firstInvalidField(GlobalKey<FormState> formKey) {
  final invalidFields = formKey.currentState?.validateGranularly();
  if (invalidFields == null || invalidFields.isEmpty) return null;
  final field = invalidFields.first;
  return InvalidFormField(
    message: field.errorText ?? 'Ada isian yang belum lengkap.',
    context: field.context,
  );
}

/// Gulir layar ke field yang gagal divalidasi setelah frame berikutnya.
void revealInvalidField(InvalidFormField field) {
  final fieldContext = field.context;
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!fieldContext.mounted) return;
    Scrollable.ensureVisible(
      fieldContext,
      alignment: 0.2,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOutCubic,
    );
  });
}

String invalidTabMessage(String tab, InvalidFormField field) =>
    'Tab "$tab" belum lengkap: ${field.message}';
