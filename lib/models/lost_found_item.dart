class LostFoundItem {
  final int? id;
  final String name;
  final String place;
  final String type;
  final String category;
  final String time;
  final bool isSaved;
  final String description;
  final String imageData;

  LostFoundItem({
    this.id,
    required this.name,
    required this.place,
    required this.type,
    required this.category,
    required this.time,
    this.isSaved = false,
    this.description = '',
    this.imageData = '',
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'place': place,
      'type': type,
      'category': category,
      'time': time,
      'isSaved': isSaved ? 1 : 0,
      'description': description,
      'imageData': imageData,
    };
  }

  factory LostFoundItem.fromMap(Map<String, dynamic> map) {
    return LostFoundItem(
      id: map['id'] as int?,
      name: map['name'] ?? '',
      place: map['place'] ?? '',
      type: map['type'] ?? 'Lost',
      category: map['category'] ?? 'Other',
      time: map['time'] ?? '',
      isSaved: (map['isSaved'] ?? 0) == 1,
      description: map['description'] ?? '',
      imageData: map['imageData'] ?? '',
    );
  }
}
