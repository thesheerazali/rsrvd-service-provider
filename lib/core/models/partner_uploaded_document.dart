import 'dart:convert';

/// One uploaded verification document on Partner Application step 3.
class PartnerUploadedDocument {
  const PartnerUploadedDocument({
    required this.id,
    required this.fileName,
    required this.docType,
    this.format = 'PDF',
    required this.uploadedAt,
    this.storagePath = '',
    this.contentType = 'application/pdf',
    this.docTypeKey = '',
  });

  final String id;
  final String fileName;
  final String docType;

  /// Stable key: `gov` | `license` | `business`.
  final String docTypeKey;

  final String format;
  final DateTime uploadedAt;

  /// GCS object path under `users/{uid}/verification/...`.
  final String storagePath;

  final String contentType;

  bool get isUploaded => storagePath.isNotEmpty;

  String get metaLine {
    final months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final d = uploadedAt;
    final date = '${months[d.month - 1]} ${d.day}, ${d.year}';
    return '$docType • $format • $date';
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'file_name': fileName,
        'doc_type': docType,
        'doc_type_key': docTypeKey,
        'format': format,
        'uploaded_at': uploadedAt.toIso8601String(),
        'storage_path': storagePath,
        'content_type': contentType,
      };

  factory PartnerUploadedDocument.fromJson(Map<String, dynamic> json) {
    return PartnerUploadedDocument(
      id: json['id'] as String? ?? '',
      fileName: json['file_name'] as String? ?? '',
      docType: json['doc_type'] as String? ?? '',
      docTypeKey: json['doc_type_key'] as String? ?? '',
      format: json['format'] as String? ?? 'PDF',
      uploadedAt: DateTime.tryParse(json['uploaded_at'] as String? ?? '') ??
          DateTime.now(),
      storagePath: json['storage_path'] as String? ?? '',
      contentType: json['content_type'] as String? ?? 'application/pdf',
    );
  }

  String encode() => jsonEncode(toJson());
}
