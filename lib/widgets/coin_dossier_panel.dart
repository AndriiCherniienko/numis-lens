import 'package:flutter/material.dart';

import '../models/coin_dossier.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import 'app_card.dart';
import 'source_badge.dart';

class CoinDossierPanel extends StatelessWidget {
  const CoinDossierPanel({
    super.key,
    this.dossier,
    this.facts = const [],
    this.loading = false,
    this.error,
    this.onRetry,
  });

  final CoinDossier? dossier;
  final List<FactCheck> facts;
  final bool loading;
  final String? error;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    if (loading) return const _LoadingCard();
    if (dossier == null) {
      if (error == null) return const SizedBox.shrink();
      return _ErrorCard(message: error!, onRetry: onRetry);
    }
    final research = dossier!;
    final confirmed =
        facts.where((fact) => fact.verdict == FactVerdict.agrees).length;
    final conflicts =
        facts.where((fact) => fact.verdict == FactVerdict.conflicts).length;

    return Column(
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _Heading(
                icon: Icons.menu_book_outlined,
                title: 'Паспорт монети',
              ),
              const SizedBox(height: 8),
              Text(
                research.summary,
                style: const TextStyle(fontSize: 13, height: 1.4),
              ),
              if (!research.supportsIdentification) ...[
                const SizedBox(height: 8),
                const Text(
                  'Варіант не підтверджено після звірки фото й вимірів.',
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.35,
                    color: AppColors.alert,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
              const SizedBox(height: 8),
              if (research.issuer.isNotEmpty)
                _Row(label: 'Емітент', value: research.issuer),
              if (research.ruler.isNotEmpty)
                _Row(label: 'Правитель', value: research.ruler),
              if (research.denomination.isNotEmpty)
                _Row(label: 'Номінал', value: research.denomination),
              if (research.dateLabel.isNotEmpty)
                _Row(label: 'Дата', value: research.dateLabel),
              if (research.mintage != null || research.mintageNote.isNotEmpty)
                _Row(
                  label: 'Тираж',
                  value: [
                    if (research.mintage != null) formatCount(research.mintage!),
                    if (research.mintageNote.isNotEmpty) research.mintageNote,
                  ].join(' · '),
                ),
              if (research.mint.isNotEmpty)
                _Row(label: 'Двір', value: research.mint),
              if (research.composition.isNotEmpty)
                _Row(label: 'Склад', value: research.composition),
              if (research.catalogRef.isNotEmpty)
                _Row(label: 'Каталог', value: research.catalogRef),
              if (research.obverse.isNotEmpty)
                _Row(label: 'Аверс', value: research.obverse),
              if (research.reverse.isNotEmpty)
                _Row(label: 'Реверс', value: research.reverse),
              if (research.context.isNotEmpty)
                _Row(label: 'Контекст', value: research.context),
            ],
          ),
        ),
        const SizedBox(height: 14),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _Heading(
                icon: Icons.fact_check_outlined,
                title: 'Звірка фактів',
              ),
              const SizedBox(height: 4),
              Text(
                '$confirmed підтверджено · $conflicts суперечить',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 4),
              for (final fact in facts) _FactTile(fact: fact),
            ],
          ),
        ),
        const SizedBox(height: 14),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _Heading(
                icon: Icons.diamond_outlined,
                title: 'Рідкісність і унікальність',
              ),
              const SizedBox(height: 8),
              Text(
                research.rarityLabel,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (research.rarityReason.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  research.rarityReason,
                  style: const TextStyle(fontSize: 12.5, height: 1.4),
                ),
              ],
              if (research.uniqueness.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  research.uniqueness,
                  style: const TextStyle(fontSize: 12.5, height: 1.4),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        _MarketCard(quotes: research.market),
        if (research.caveats.isNotEmpty) ...[
          const SizedBox(height: 14),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _Heading(
                  icon: Icons.warning_amber_rounded,
                  title: 'Застереження',
                ),
                const SizedBox(height: 8),
                for (final caveat in research.caveats)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text(
                      '• $caveat',
                      style: const TextStyle(fontSize: 12.5, height: 1.35),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _MarketCard extends StatelessWidget {
  const _MarketCard({required this.quotes});

  final List<MarketQuote> quotes;

  @override
  Widget build(BuildContext context) {
    final sold = quotes.where((quote) => quote.isSold).toList(growable: false);
    final asking =
        quotes.where((quote) => !quote.isSold).toList(growable: false);
    final venues = quotes.map((quote) => quote.venue).toSet().join(', ');

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _Heading(
            icon: Icons.storefront_outlined,
            title: 'Ринки збуту',
          ),
          const SizedBox(height: 6),
          Text(
            quotes.isEmpty
                ? 'Для цього типу немає надійного цінового орієнтира.'
                : 'Останні орієнтири продажів і запитів. Це не жива стрічка аукціону.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          if (venues.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              venues,
              style: const TextStyle(fontSize: 11.5, height: 1.35),
            ),
          ],
          if (sold.isNotEmpty) ...[
            const SizedBox(height: 12),
            const _GroupLabel('Продані'),
            for (final quote in sold) _QuoteTile(quote: quote),
          ],
          if (asking.isNotEmpty) ...[
            const SizedBox(height: 12),
            const _GroupLabel('Запити / активні'),
            for (final quote in asking) _QuoteTile(quote: quote),
          ],
          const SizedBox(height: 10),
          Text(
            '«Типовий діапазон» — оцінка моделі за цим типом. '
            '«Згаданий продаж» теж треба перевірити на майданчику: номер лота не вигадується.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontSize: 10,
                ),
          ),
        ],
      ),
    );
  }
}

class _QuoteTile extends StatelessWidget {
  const _QuoteTile({required this.quote});

  final MarketQuote quote;

  @override
  Widget build(BuildContext context) {
    final when = [
      if (quote.grade.isNotEmpty) quote.grade,
      if (quote.whenLabel.isNotEmpty) quote.whenLabel,
      quote.basisLabel,
    ].join(' · ');
    final title = quote.title.isEmpty ? quote.venue : quote.title;

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SourceBadge(code: quote.code),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${quote.venue} · $when',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                if (quote.note.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      quote.note,
                      style: const TextStyle(fontSize: 11, height: 1.3),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            _price(quote),
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }

  String _price(MarketQuote quote) {
    final low = quote.priceLowUsd;
    final high = quote.priceHighUsd;
    if (low != null && high != null && (high - low).abs() >= 1) {
      return formatRange(low, high);
    }
    if (quote.priceUsd != null) return formatUsd(quote.priceUsd!);
    return '—';
  }
}

class _FactTile extends StatelessWidget {
  const _FactTile({required this.fact});

  final FactCheck fact;

  @override
  Widget build(BuildContext context) {
    final color = switch (fact.verdict) {
      FactVerdict.agrees => AppColors.patina,
      FactVerdict.conflicts => AppColors.alert,
      FactVerdict.unknown => AppColors.muted,
    };
    final icon = switch (fact.verdict) {
      FactVerdict.agrees => Icons.check_circle_outline,
      FactVerdict.conflicts => Icons.error_outline,
      FactVerdict.unknown => Icons.help_outline,
    };
    final body = [
      if (fact.claim.isNotEmpty) fact.claim,
      if (fact.detail.isNotEmpty) fact.detail,
    ].join('. ');

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${fact.aspect.isEmpty ? 'Ознака' : fact.aspect} · ${fact.verdictLabel}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                ),
                if (body.isNotEmpty)
                  Text(
                    body,
                    style: const TextStyle(fontSize: 12, height: 1.35),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading({required this.icon, required this.title});

  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: AppColors.bronzeDark),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
          ),
        ),
      ],
    );
  }
}

class _GroupLabel extends StatelessWidget {
  const _GroupLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: TextStyle(
        fontSize: 10,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.6,
        color: Theme.of(context).textTheme.bodySmall?.color,
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 88,
            child: Text(label, style: Theme.of(context).textTheme.bodySmall),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontSize: 12.5, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}

class _LoadingCard extends StatelessWidget {
  const _LoadingCard();

  @override
  Widget build(BuildContext context) {
    return const AppCard(
      child: Row(
        children: [
          SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              'Звіряємо тип із вимірами, оцінюємо рідкісність і збираємо орієнтири ринків…',
              style: TextStyle(fontSize: 12.5, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Досьє не зібралося',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          Text(message, style: const TextStyle(fontSize: 12.5, height: 1.4)),
          if (onRetry != null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(onPressed: onRetry, child: const Text('Ще раз')),
            ),
        ],
      ),
    );
  }
}
