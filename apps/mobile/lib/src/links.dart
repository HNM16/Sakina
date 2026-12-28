/// Links and codes that lead to a person or a channel.
library;

import 'package:flutter/foundation.dart';

/// What a link or a code names: an @name, or the token of a person's own link.
@immutable
class SakinaLink {
  const SakinaLink.name(String this.username) : token = null;
  const SakinaLink.token(String this.token) : username = null;

  /// In small letters, without the @.
  final String? username;
  final String? token;

  @override
  bool operator ==(Object other) =>
      other is SakinaLink && other.username == username && other.token == token;

  @override
  int get hashCode => Object.hash(username, token);

  @override
  String toString() => 'SakinaLink(${username ?? '+…'})';
}

abstract final class SakinaLinks {
  /// The address links begin with, https and without a slash at the end. Empty
  /// until the owner has one: while it is, no screen offers a link to copy or
  /// to send.
  static const site = String.fromEnvironment('SAKINA_SITE');

  static const _scheme = 'sakina:';

  /// 5 to 32 of a-z, 0-9 and _, a letter first.
  static final _username = RegExp(r'^[a-z][a-z0-9_]{4,31}$');
  static final _token = RegExp(r'^[A-Za-z0-9_-]{16,64}$');

  /// What a code to be scanned holds: 'sakina:name' or 'sakina:+token'.
  static String codeFor({String? username, String? token}) {
    assert((username == null) != (token == null), 'one of the two');
    return '$_scheme${username == null ? '+$token' : username.toLowerCase()}';
  }

  /// What a scanned code or a pasted address leads to, or null when it is not
  /// one of ours.
  static SakinaLink? read(String text, {@visibleForTesting String site = SakinaLinks.site}) {
    final clean = text.trim();
    if (clean.toLowerCase().startsWith(_scheme)) return _named(clean.substring(_scheme.length));
    if (site.isEmpty) return null;
    final ours = Uri.tryParse(site);
    final uri = Uri.tryParse(clean.contains('://') ? clean : 'https://$clean');
    if (ours == null || uri == null || uri.host.isEmpty) return null;
    if (uri.host.toLowerCase() != ours.host.toLowerCase()) return null;
    if (uri.scheme != 'https' && uri.scheme != 'http') return null;
    final parts = uri.pathSegments.where((s) => s.isNotEmpty).toList();
    return parts.length == 1 ? _named(parts.single) : null;
  }

  static SakinaLink? _named(String name) {
    if (name.startsWith('+')) {
      final token = name.substring(1);
      return _token.hasMatch(token) ? SakinaLink.token(token) : null;
    }
    final username = (name.startsWith('@') ? name.substring(1) : name).toLowerCase();
    return _username.hasMatch(username) ? SakinaLink.name(username) : null;
  }
}
