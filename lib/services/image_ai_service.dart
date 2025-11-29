import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;

class ImageAIService {
  static const String _apiKey = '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';
  /*static const String _endpoint =
      'https://api-inference.huggingface.co/models/black-forest-labs/FLUX.1-schnell';*/
  static const String _endpoint =
      'https://kiohpkk772a7q537.us-east-1.aws.endpoints.huggingface.cloud';

  static Future<Uint8List> generateSquareImage(
      String prompt, {
        int size = 512,
        int steps = 25,
        double guidanceScale = 7.5,
      }) async {
    if (_apiKey.isEmpty || !_apiKey.startsWith('hf_')) {
      throw 'Configura tu Hugging Face API Token (hf_...).';
    }

    final uri = Uri.parse(_endpoint);

    final body = {
      "inputs": prompt,
      "parameters": {
        "num_inference_steps": steps,
        "guidance_scale": guidanceScale,
        "width": size,
        "height": size,
      }
    };

    final res = await http.post(
      uri,
      headers: {
        "Authorization": "Bearer $_apiKey",
        "Content-Type": "application/json; charset=UTF-8",
        "Accept": "image/png",
      },
      body: jsonEncode(body),
    );

    final contentType = res.headers['content-type'] ?? '';

    // ÉXITO
    if (res.statusCode == 200) {
      if (contentType.contains("application/json")) {
        final jsonErr = jsonDecode(res.body);
        throw "La API devolvió JSON en vez de imagen: $jsonErr";
      }
      return res.bodyBytes;
    }

    // ERRORES
    print("STATUS: ${res.statusCode}");
    print("URL: ${res.request?.url}");
    print("HEADERS: ${res.headers}");
    print("BODY: ${res.body}");

    switch (res.statusCode) {
      case 401:
        throw "401: Token inválido o faltante.";
      case 403:
        throw "403: Acceso denegado. Licencia del modelo no aceptada.";
      case 404:
        throw "404: Endpoint no encontrado. Revisa la URL.";
      case 503:
        throw "503: El modelo está cargando. Intenta nuevamente.";
      default:
        throw "Error ${res.statusCode}: ${res.body}";
    }
  }
}

/*import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;

class ImageAIService {
  // Tu API KEY de OpenAI (puede ser sk-proj..., funciona igual)
  static const String _apiKey = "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";  // <-- pon la tuya

  static Future<Uint8List> generateSquareImage(
      String userPrompt, {
        int size = 1024,
      }) async {
    if (_apiKey.isEmpty || !_apiKey.startsWith("sk-")) {
      throw "Configura una OpenAI API Key válida.";
    }

    // Prompt final (no visible en la UI)
    final finalPrompt =
        "$userPrompt, fondo negro, alto nivel de detalle";

    // Tamaños permitidos por OpenAI
    final acceptedSizes = {
      256: "256x256",
      512: "512x512",
      1024: "1024x1024",
    };

    final openAISize = acceptedSizes[size] ?? "1024x1024";

    // ✔ Endpoint actual válido (2025)
    final uri = Uri.parse("https://api.openai.com/v1/images/generations");

    final body = jsonEncode({
      "model": "gpt-image-1",
      "prompt": finalPrompt,
      "size": openAISize,
      "quality": "high",  // válido
      // 👇 response_format eliminado porque ya no existe
    });

    final res = await http.post(
      uri,
      headers: {
        "Authorization": "Bearer $_apiKey",
        "Content-Type": "application/json",
      },
      body: body,
    );

    if (res.statusCode != 200) {
      print("STATUS: ${res.statusCode}");
      print("BODY: ${res.body}");
      throw "Error generando imagen: ${res.body}";
    }

    final jsonRes = jsonDecode(res.body);

    // gpt-image-1 siempre devuelve b64_json aquí
    final b64 = jsonRes["data"][0]["b64_json"];

    return base64Decode(b64);
  }
}*/