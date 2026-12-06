import 'package:http/http.dart' as http;

import '../ai/ai_chat_client.dart';
import '../models/coin_dossier.dart';
import 'artifact_lookup.dart';
import 'coin_dossier_service.dart';
import 'online_identification_service.dart';

/// One entry point for the two AI passes. The screen does not build HTTP calls.
class CoinLookup {
  CoinLookup({http.Client? client})
      : _client = client ?? http.Client(),
        _ownsClient = client == null {
    final chat = AiChatClient(_client);
    identification = OnlineIdentificationService(chat);
    dossier = CoinDossierService(chat);
    artifacts = ArtifactLookup(chat);
  }

  final http.Client _client;
  final bool _ownsClient;
  late final OnlineIdentificationService identification;
  late final CoinDossierService dossier;
  late final ArtifactLookup artifacts;

  Future<OnlineIdentificationResult> identify({
    required OnlineAiConfig config,
    required List<String> imagePaths,
    double? weightG,
    double? diameterMm,
    String? metalLabel,
    String? legend,
  }) {
    return identification.identify(
      config: config,
      imagePaths: imagePaths,
      weightG: weightG,
      diameterMm: diameterMm,
      metalLabel: metalLabel,
      legend: legend,
    );
  }

  Future<CoinDossier> research({
    required OnlineAiConfig config,
    required OnlineCoinGuess guess,
    required double weightG,
    required double diameterMm,
    required String metalLabel,
    String? legend,
    List<String> imagePaths = const [],
  }) {
    return dossier.research(
      config: config,
      guess: guess,
      weightG: weightG,
      diameterMm: diameterMm,
      metalLabel: metalLabel,
      legend: legend,
      imagePaths: imagePaths,
    );
  }

  void close() {
    if (_ownsClient) _client.close();
  }
}
