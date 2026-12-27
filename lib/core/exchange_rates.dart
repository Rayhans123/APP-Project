import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;

import 'currencies.dart';

/// URL endpoint kurs milik sendiri (serverless function Vercel `api/rates`).
///
/// Bisa diganti lewat `--dart-define=RATES_API_URL=https://...`.
const String _ratesApiOverride = String.fromEnvironment('RATES_API_URL');

/// Public fallback endpoint used by the mobile apps when no proxy URL is set.
/// It returns USD-based rates in the same `{ rates: { ... } }` shape as the
/// Vercel `/api/rates` function.
const String _publicUsdRatesUrl = 'https://open.er-api.com/v6/latest/USD';

/// True when the app can fetch live rates. Every platform can reach a rate
/// source now: the mobile apps use the public endpoint or `RATES_API_URL`,
/// while the web build uses its own `/api/rates` function.
bool get liveRatesAvailable => true;

String get ratesApiUrl {
  final override = _ratesApiOverride.trim();
  if (override.isNotEmpty) return override;
  if (kIsWeb) return '/api/rates';
  return _publicUsdRatesUrl;
}

/// Reference USD-based rates (how many units of a currency one USD buys).
/// Used only when no live or saved rate is available yet, so a foreign wallet
/// is never treated as 1:1 with the primary currency.
const Map<String, double> fallbackUsdRates = {
  'USD': 1,
  'IDR': 16300,
  'EUR': 0.92,
  'SGD': 1.34,
  'MYR': 4.45,
  'JPY': 156,
  'GBP': 0.79,
  'AUD': 1.53,
};

/// Reference rates relative to [primary], ready for [toPrimaryAmount].
Map<String, double> fallbackRatesFor(String primary) =>
    primaryRatesFromUsd(fallbackUsdRates, primary);

/// Converts a USD-based rate table (how many units of each currency one USD
/// is worth) into the map used by [toPrimaryAmount]: how many units of
/// [primary] one unit of each currency is worth.
Map<String, double> primaryRatesFromUsd(
  Map<String, double> usdRates,
  String primary,
) {
  final code = primary.trim().toUpperCase();
  final primaryPerUsd = usdRates[code];
  if (primaryPerUsd == null || primaryPerUsd <= 0) return {};
  final result = <String, double>{};
  for (final currency in appCurrencies) {
    if (currency.code == code) continue;
    final perUsd = usdRates[currency.code];
    if (perUsd == null || perUsd <= 0) continue;
    result[currency.code] = primaryPerUsd / perUsd;
  }
  return result;
}

/// Re-expresses rates stored relative to [oldPrimary] so they are relative to
/// [newPrimary], using cross rates. Returns an empty map when the old rates do
/// not contain [newPrimary]. Used as an offline fallback.
Map<String, double> rebaseRates({
  required String oldPrimary,
  required String newPrimary,
  required Map<String, double> oldRates,
}) {
  final oldCode = oldPrimary.trim().toUpperCase();
  final newCode = newPrimary.trim().toUpperCase();
  if (oldCode == newCode) return Map<String, double>.from(oldRates);
  double? valueInOld(String code) {
    if (code == oldCode) return 1;
    final value = oldRates[code];
    return (value != null && value > 0) ? value : null;
  }

  final newInOld = valueInOld(newCode);
  if (newInOld == null) return {};
  final result = <String, double>{};
  for (final currency in appCurrencies) {
    if (currency.code == newCode) continue;
    final value = valueInOld(currency.code);
    if (value == null) continue;
    result[currency.code] = value / newInOld;
  }
  return result;
}

/// Fetches the latest exchange rates from the Vercel `/api/rates` endpoint
/// (which proxies a free USD-based rate source).
class ExchangeRateService {
  ExchangeRateService({http.Client? client, this.endpoint})
    : _client = client ?? http.Client();

  final http.Client _client;
  final String? endpoint;

  /// Downloads latest rates, keyed by currency code with USD as base.
  Future<Map<String, double>> fetchUsdRates() async {
    final url = (endpoint ?? ratesApiUrl).trim();
    final response = await _client
        .get(Uri.parse(url), headers: const {'Accept': 'application/json'})
        .timeout(const Duration(seconds: 12));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw HttpRateException('Kurs gagal diambil (${response.statusCode}).');
    }
    final decoded = jsonDecode(response.body);
    final raw = decoded is Map ? decoded['rates'] : null;
    if (raw is! Map) {
      throw const HttpRateException('Format kurs tidak valid.');
    }
    final rates = <String, double>{};
    for (final entry in raw.entries) {
      final value = entry.value;
      if (value is num && value > 0) {
        rates[entry.key.toString().toUpperCase()] = value.toDouble();
      }
    }
    return rates;
  }

  /// Latest rates relative to [primary], ready for [toPrimaryAmount].
  Future<Map<String, double>> fetchRatesFor(String primary) async {
    final usd = await fetchUsdRates();
    final rates = primaryRatesFromUsd(usd, primary);
    if (rates.isEmpty) {
      throw const HttpRateException('Kurs untuk mata uang ini belum tersedia.');
    }
    return rates;
  }
}

class HttpRateException implements Exception {
  const HttpRateException(this.message);
  final String message;

  @override
  String toString() => message;
}
