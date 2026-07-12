class AdminConfig {
  const AdminConfig._();

  static const String adminEmail = 'mehralfatima22@gmail.com';

  static bool isAdminEmail(String? email) {
    return email?.trim().toLowerCase() == adminEmail;
  }
}
