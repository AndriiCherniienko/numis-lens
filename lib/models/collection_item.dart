import 'coin_grade.dart';
import 'scan_subject.dart';

class CollectionItem {
  const CollectionItem({
    required this.id,
    required this.coinTypeId,
    required this.weightG,
    required this.diameterMm,
    required this.addedAt,
    this.obversePath,
    this.reversePath,
    this.legend,
    this.purchasePriceUsd,
    this.note,
    this.grade,
    this.customName,
    this.customCountry,
    this.customYear,
    this.customMetal,
    this.dossierJson,
    this.seller,
    this.acquiredAt,
    this.setName,
    this.subject = ScanSubject.coin,
    this.lengthMm = 0,
    this.pieceForm,
  });

  final String id;
  final String coinTypeId;
  final double weightG;
  final double diameterMm;
  final DateTime addedAt;
  final String? obversePath;
  final String? reversePath;
  final String? legend;
  final double? purchasePriceUsd;
  final String? note;
  final CoinGrade? grade;

  /// Set for coins identified online but absent from the local catalog.
  final String? customName;
  final String? customCountry;
  final String? customYear;
  final String? customMetal;

  /// Research dossier saved with an online identification.
  final String? dossierJson;

  /// Where this specimen was bought. Empty when unknown.
  final String? seller;

  /// When the specimen was bought, if the collector recorded it.
  final DateTime? acquiredAt;

  /// Personal set label, such as a series the collector is building.
  final String? setName;

  /// Coin keeps the numismatic path. Artifact is a chain, fragment or other find.
  final ScanSubject subject;

  /// Length of a non-coin object, in millimetres. Zero means it was not measured.
  final double lengthMm;

  /// intact or fragment. Null when the user did not say.
  final String? pieceForm;

  bool get isArtifact => subject == ScanSubject.artifact;

  CollectionItem copyWith({
    double? purchasePriceUsd,
    String? note,
    CoinGrade? grade,
    String? dossierJson,
    String? seller,
    DateTime? acquiredAt,
    String? setName,
    bool clearPurchasePrice = false,
    bool clearNote = false,
    bool clearGrade = false,
    bool clearDossier = false,
    bool clearSeller = false,
    bool clearAcquiredAt = false,
    bool clearSetName = false,
  }) {
    return CollectionItem(
      id: id,
      coinTypeId: coinTypeId,
      weightG: weightG,
      diameterMm: diameterMm,
      addedAt: addedAt,
      obversePath: obversePath,
      reversePath: reversePath,
      legend: legend,
      purchasePriceUsd:
          clearPurchasePrice ? null : purchasePriceUsd ?? this.purchasePriceUsd,
      note: clearNote ? null : note ?? this.note,
      grade: clearGrade ? null : grade ?? this.grade,
      customName: customName,
      customCountry: customCountry,
      customYear: customYear,
      customMetal: customMetal,
      dossierJson: clearDossier ? null : dossierJson ?? this.dossierJson,
      seller: clearSeller ? null : seller ?? this.seller,
      acquiredAt: clearAcquiredAt ? null : acquiredAt ?? this.acquiredAt,
      setName: clearSetName ? null : setName ?? this.setName,
      subject: subject,
      lengthMm: lengthMm,
      pieceForm: pieceForm,
    );
  }

  CollectionItem copyWithImages({
    required String? obversePath,
    required String? reversePath,
  }) {
    return CollectionItem(
      id: id,
      coinTypeId: coinTypeId,
      weightG: weightG,
      diameterMm: diameterMm,
      addedAt: addedAt,
      obversePath: obversePath,
      reversePath: reversePath,
      legend: legend,
      purchasePriceUsd: purchasePriceUsd,
      note: note,
      grade: grade,
      customName: customName,
      customCountry: customCountry,
      customYear: customYear,
      customMetal: customMetal,
      dossierJson: dossierJson,
      seller: seller,
      acquiredAt: acquiredAt,
      setName: setName,
      subject: subject,
      lengthMm: lengthMm,
      pieceForm: pieceForm,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'coinTypeId': coinTypeId,
        'weightG': weightG,
        'diameterMm': diameterMm,
        'addedAt': addedAt.toIso8601String(),
        'obversePath': obversePath,
        'reversePath': reversePath,
        'legend': legend,
        'purchasePriceUsd': purchasePriceUsd,
        'note': note,
        'grade': grade?.code,
        'customName': customName,
        'customCountry': customCountry,
        'customYear': customYear,
        'customMetal': customMetal,
        'dossierJson': dossierJson,
        'seller': seller,
        'acquiredAt': acquiredAt?.toIso8601String(),
        'setName': setName,
        'subject': subject.name,
        'lengthMm': lengthMm,
        'pieceForm': pieceForm,
      };

  factory CollectionItem.fromJson(Map<String, dynamic> json) => CollectionItem(
        id: json['id'] as String,
        coinTypeId: json['coinTypeId'] as String,
        weightG: (json['weightG'] as num).toDouble(),
        diameterMm: (json['diameterMm'] as num).toDouble(),
        addedAt: DateTime.parse(json['addedAt'] as String),
        obversePath: json['obversePath'] as String?,
        reversePath: json['reversePath'] as String?,
        legend: json['legend'] as String?,
        purchasePriceUsd: (json['purchasePriceUsd'] as num?)?.toDouble(),
        note: json['note'] as String?,
        grade: CoinGrade.fromCode(json['grade'] as String?),
        customName: json['customName'] as String?,
        customCountry: json['customCountry'] as String?,
        customYear: json['customYear'] as String?,
        customMetal: json['customMetal'] as String?,
        dossierJson: json['dossierJson'] as String?,
        seller: json['seller'] as String?,
        acquiredAt: DateTime.tryParse('${json['acquiredAt'] ?? ''}'),
        setName: json['setName'] as String?,
        subject: ScanSubject.fromStorage(json['subject']),
        lengthMm: (json['lengthMm'] as num?)?.toDouble() ?? 0,
        pieceForm: PieceForm.fromStorage(json['pieceForm'])?.name,
      );
}
