import 'dart:convert';
import 'package:http/http.dart' as http;

class NextDnsService {
  final String profileId;
  final String apiKey;

  NextDnsService({required this.profileId, required this.apiKey});

  Map<String, String> get _headers => {
        'X-Api-Key': apiKey,
        'Content-Type': 'application/json',
      };

  Future<bool> blockDomain(String domain) async {
    final uri = Uri.parse('https://api.nextdns.io/profiles/$profileId/denylist');
    final res = await http.post(
      uri,
      headers: _headers,
      body: jsonEncode({'id': domain.trim().toLowerCase(), 'active': true}),
    );
    return res.statusCode == 200 || res.statusCode == 204;
  }

  Future<bool> unblockDomain(String domain) async {
    final clean = domain.trim().toLowerCase();
    final uri = Uri.parse('https://api.nextdns.io/profiles/$profileId/denylist/$clean');
    final res = await http.delete(uri, headers: _headers);
    return res.statusCode == 200 || res.statusCode == 204;
  }

  Future<void> enableAntiBypass() async {
    final uri = Uri.parse('https://api.nextdns.io/profiles/$profileId/security');
    await http.patch(
      uri,
      headers: _headers,
      body: jsonEncode({'blockBypassMethods': true}),
    );
  }
}