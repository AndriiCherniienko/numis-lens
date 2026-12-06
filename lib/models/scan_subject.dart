/// What the camera flow is photographing. Coins keep the numismatic path.
enum ScanSubject {
  coin,
  artifact;

  static ScanSubject fromStorage(Object? raw) {
    if (raw == ScanSubject.artifact.name) return ScanSubject.artifact;
    return ScanSubject.coin;
  }

  bool get isArtifact => this == ScanSubject.artifact;

  String get label => switch (this) {
        ScanSubject.coin => 'Монета',
        ScanSubject.artifact => 'Предмет',
      };
}

/// Whether a non-coin object is whole or only a piece. Unset when unknown.
enum PieceForm {
  intact,
  fragment;

  static PieceForm? fromStorage(Object? raw) {
    final text = '$raw'.trim().toLowerCase();
    if (text == PieceForm.intact.name || text == 'ціле' || text == 'whole') {
      return PieceForm.intact;
    }
    if (text == PieceForm.fragment.name ||
        text == 'фрагмент' ||
        text == 'fragment') {
      return PieceForm.fragment;
    }
    return null;
  }

  String get label => switch (this) {
        PieceForm.intact => 'Ціле',
        PieceForm.fragment => 'Фрагмент',
      };
}
