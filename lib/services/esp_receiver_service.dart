import 'dart:async';
import 'dart:convert';
import 'dart:io';

class EspReceiverService {
  HttpServer? _server;
  bool get isRunning => _server != null;
  int? get port => _server?.port;

  Future<List<String>> getLocalIpv4Addresses() async {
    final ips = <String>[];
    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLoopback: false,
      );
      for (final iface in interfaces) {
        for (final addr in iface.addresses) {
          if (!addr.isLoopback && !addr.isLinkLocal) {
            ips.add(addr.address);
          }
        }
      }
    } catch (_) {
      // Ignore interface query failures on restricted devices.
    }
    return ips;
  }

  Future<void> start({
    required int port,
    required void Function(Map<String, dynamic> payload) onPayload,
    void Function(String error)? onError,
  }) async {
    await stop();
    try {
      final server = await HttpServer.bind(
        InternetAddress.anyIPv4,
        port,
        shared: true,
      );
      _server = server;
      server.listen(
        (HttpRequest request) async {
          try {
            request.response.headers
                .set('Access-Control-Allow-Origin', '*');
            request.response.headers.set(
              'Access-Control-Allow-Methods',
              'GET, POST, OPTIONS',
            );
            request.response.headers.set(
              'Access-Control-Allow-Headers',
              'Content-Type',
            );

            if (request.method == 'OPTIONS') {
              request.response.statusCode = HttpStatus.noContent;
              await request.response.close();
              return;
            }

            if (request.method == 'GET' &&
                (request.uri.path == '/health' || request.uri.path == '/')) {
              request.response.statusCode = HttpStatus.ok;
              request.response.headers.contentType = ContentType.json;
              request.response.write(
                jsonEncode(<String, dynamic>{
                  'status': 'listening',
                  'endpoint': '/api/vitals',
                }),
              );
              await request.response.close();
              return;
            }

            if (request.method == 'POST' &&
                (request.uri.path == '/api/vitals' ||
                    request.uri.path == '/vitals' ||
                    request.uri.path == '/')) {
              final body = await utf8.decoder.bind(request).join();
              final decoded = jsonDecode(body);
              if (decoded is Map<String, dynamic>) {
                onPayload(decoded);
                request.response.statusCode = HttpStatus.ok;
                request.response.headers.contentType = ContentType.json;
                request.response.write(
                  jsonEncode(<String, dynamic>{'status': 'ok'}),
                );
              } else {
                request.response.statusCode = HttpStatus.badRequest;
                request.response.write('{"error":"expected json object"}');
              }
              await request.response.close();
              return;
            }

            request.response.statusCode = HttpStatus.notFound;
            request.response.write('{"error":"not found"}');
            await request.response.close();
          } catch (e) {
            try {
              request.response.statusCode = HttpStatus.badRequest;
              await request.response.close();
            } catch (_) {}
            onError?.call(e.toString());
          }
        },
        onError: (Object error) {
          onError?.call(error.toString());
        },
      );
    } catch (e) {
      _server = null;
      onError?.call(e.toString());
      rethrow;
    }
  }

  Future<void> stop() async {
    final s = _server;
    _server = null;
    if (s != null) {
      await s.close(force: true);
    }
  }
}
