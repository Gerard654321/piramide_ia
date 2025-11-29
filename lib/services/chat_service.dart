import 'dart:convert';
import 'package:http/http.dart' as http;

class ChatService {
  static const String _geminiKey = 'AIzaSyDIxV8xMAIEeEZNEvn2dpSR7XT9SxPv2gQ';

  static const String _geminiEndpoint = 'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent';

  static Future<String> askNeura(String prompt) async {
    final response = await http.post(
      Uri.parse('$_geminiEndpoint?key=$_geminiKey'),
      headers: {
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'contents': [
          {
            'role': 'user',
            'parts': [
              {'text':
              'Eres Neura, un asistente holográfico 3D amable, futurista y que responde siempre en español. Responde a la siguiente pregunta **usando únicamente texto plano, sin negritas, sin viñetas y sin Markdown de ningún tipo**: $prompt'
              }
            ],
          },
        ],

        'generationConfig': {
          'maxOutputTokens': 2048,
        }

      }),
    );

    //print("Status: ${response.statusCode}");
    //print("Body: ${utf8.decode(response.bodyBytes)}");

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);

      return data['candidates'][0]['content']['parts'][0]['text'];

    } else {
      final errorBody = utf8.decode(response.bodyBytes);
      throw Exception('Error con Gemini (Google): ${response.statusCode}. Respuesta: $errorBody');
    }
  }
}