import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;

class ImageAIService {
  static const String _apiKey = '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';
  static const String _endpoint =
      'https://api-inference.huggingface.co/models/black-forest-labs/FLUX.1-schnell';

  static Future<Uint8List> generateSquareImage(
      String prompt, {
        int size = 512,
        int steps = 20,
        double guidanceScale = 7.5,
      }) async {
    if (_apiKey.isEmpty || !_apiKey.startsWith('hf')) {
      throw 'Configura tu Hugging Face API Token (hf_...).';
    }

    final uri = Uri.parse(_endpoint.trim());

    final res = await http.post(
      uri,
      headers: {
        'Authorization': 'Bearer $_apiKey',
        'Content-Type': 'application/json',
        'Accept': 'image/png',
      },
      body: jsonEncode({
        "inputs": prompt,
        "parameters": {
          "width": size,
          "height": size,
          "num_inference_steps": steps,
          "guidance_scale": guidanceScale,
        },
        "options": {"wait_for_model": true}
      }),
    );

    final reqUrl = res.request?.url.toString() ?? '(desconocido)';
    final ct = res.headers['content-type'] ?? '(sin content-type)';

    if (res.statusCode == 200) {
      if (ct.contains('application/json')) {
        final j = jsonDecode(utf8.decode(res.bodyBytes));
        throw 'La API devolvió JSON en vez de imagen. URL: $reqUrl, CT: $ct, Res: $j';
      }
      return res.bodyBytes;
    }

    if (ct.contains('text/html')) {
      throw 'HTTP ${res.statusCode}: respuesta HTML (no imagen). '
          'Probable URL incorrecta o redirección. Petición a: $reqUrl';
    }
    if (res.statusCode == 401) throw '401: Token inválido/faltante.';
    if (res.statusCode == 403) {
      throw '403: Acceso denegado. Si usas un modelo “gated” acepta su licencia '
          'o quédate con este endpoint público. Petición a: $reqUrl';
    }
    if (res.statusCode == 404) throw '404: Modelo/endpoint no encontrado. URL: $reqUrl';
    if (res.statusCode == 503) {
      throw '503: El modelo se está cargando o la Inference API no está habilitada. Intenta de nuevo.';
    }

    final preview = _preview(res.body);
    throw 'Error ${res.statusCode} (CT: $ct) URL: $reqUrl Detalle: $preview';
  }

  static String _preview(String s, {int max = 280}) {
    s = s.replaceAll('\n', ' ');
    return s.length > max ? '${s.substring(0, max)}…' : s;
  }
}