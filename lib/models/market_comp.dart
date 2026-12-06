enum CompStatus { sold, active }

class MarketComp {
  const MarketComp({
    required this.id,
    required this.source,
    required this.sourceCode,
    required this.status,
    required this.price,
    required this.grade,
    required this.date,
    required this.url,
  });

  final String id;
  final String source;
  final String sourceCode;
  final CompStatus status;
  final double price;
  final String grade;
  final DateTime date;
  final String url;

  bool get isSold => status == CompStatus.sold;

  bool get isUser => id.startsWith('user-');

  Map<String, dynamic> toJson() => {
        'id': id,
        'source': source,
        'sourceCode': sourceCode,
        'status': status.name,
        'price': price,
        'grade': grade,
        'date': date.toIso8601String(),
        'url': url,
      };

  factory MarketComp.fromJson(Map<String, dynamic> json) => MarketComp(
        id: json['id'] as String,
        source: json['source'] as String,
        sourceCode: json['sourceCode'] as String,
        status: CompStatus.values.firstWhere(
          (value) => value.name == json['status'],
          orElse: () => CompStatus.sold,
        ),
        price: (json['price'] as num).toDouble(),
        grade: json['grade'] as String,
        date: DateTime.parse(json['date'] as String),
        url: (json['url'] as String?) ?? '',
      );
}
