class ApiConfig {
  ApiConfig._();

  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:3000/api',
  );

  static const String categoriesEndpoint = '/categories';

  static Uri categoriesUri() => Uri.parse('$baseUrl$categoriesEndpoint');

  static Uri categoryByIdUri(String id) =>
      Uri.parse('$baseUrl$categoriesEndpoint/$id');

  static Uri probeUri() => Uri.parse('https://clients3.google.com/generate_204');
}
