class ItemClaim {
  final int? id;
  final int itemId;
  final String itemName;
  final String claimantName;
  final String studentId;
  final String email;
  final String contact;
  final String reason;
  final String status;
  final String createdAt;

  ItemClaim({
    this.id,
    required this.itemId,
    required this.itemName,
    required this.claimantName,
    required this.studentId,
    required this.email,
    required this.contact,
    required this.reason,
    this.status = 'Pending',
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'itemId': itemId,
      'itemName': itemName,
      'claimantName': claimantName,
      'studentId': studentId,
      'email': email,
      'contact': contact,
      'reason': reason,
      'status': status,
      'createdAt': createdAt,
    };
  }

  factory ItemClaim.fromMap(Map<String, dynamic> map) {
    return ItemClaim(
      id: map['id'] as int?,
      itemId: map['itemId'] as int,
      itemName: map['itemName'] as String,
      claimantName: map['claimantName'] as String,
      studentId: map['studentId'] as String,
      email: map['email'] as String,
      contact: map['contact'] as String,
      reason: map['reason'] as String,
      status: map['status'] as String,
      createdAt: map['createdAt'] as String,
    );
  }
}
