import 'package:quinco/src/rust/domain/document.dart';

extension DocumentCopyWith on Document {
  Document copyWith({
    String? id,
    int? wid,
    String? title,
    String? emoji,
    int? kind,
    bool? isFavorite,
    bool? isLock,
    bool? isDelete,
    String? deletedAt,
    String? createdAt,
    String? updatedAt,
  }) {
    return Document(
      id: id ?? this.id,
      wid: wid ?? this.wid,
      title: title ?? this.title,
      emoji: emoji ?? this.emoji,
      kind: kind ?? this.kind,
      isFavorite: isFavorite ?? this.isFavorite,
      isLock: isLock ?? this.isLock,
      isDelete: isDelete ?? this.isDelete,
      deletedAt: deletedAt ?? this.deletedAt,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
