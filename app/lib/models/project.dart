const projectTypes = [
  'Хакатон',
  'Pet-проект',
  'Учебный проект',
  'Коммерческий проект',
];

class Project {
  const Project({
    required this.id,
    required this.title,
    required this.type,
    required this.author,
    required this.currentMembers,
    required this.maxMembers,
    required this.description,
    required this.skills,
    required this.location,
    this.deadline,
    this.status = 'Открыт',
    this.ownerId,
    this.myApplicationId,
    this.myApplicationStatus,
  });

  factory Project.fromJson(Map<String, dynamic> json) {
    final rawDeadline = (json['deadline'] as String?)?.trim();
    return Project(
      id: json['id'] as int,
      ownerId: json['ownerId'] as int?,
      title: json['title'] as String,
      type: json['type'] as String,
      author: json['author'] as String,
      currentMembers: json['currentMembers'] as int,
      maxMembers: json['maxMembers'] as int,
      description: json['description'] as String,
      skills: List<String>.from(json['skills'] as List<dynamic>),
      location: json['location'] as String,
      deadline: rawDeadline == null || rawDeadline.isEmpty ? null : rawDeadline,
      status: json['status'] as String? ?? 'Открыт',
      myApplicationId: json['myApplicationId'] as int?,
      myApplicationStatus: json['myApplicationStatus'] as String?,
    );
  }

  final int id;
  final int? ownerId;
  final String title;
  final String type;
  final String author;
  final int currentMembers;
  final int maxMembers;
  final String description;
  final List<String> skills;
  final String location;
  final String? deadline;
  final String status;
  final int? myApplicationId;
  final String? myApplicationStatus;

  bool get isFull => currentMembers >= maxMembers;

  bool get isClosed => status == 'Закрыт';

  String get displayStatus {
    if (ownerId == null) return 'Без владельца';
    if (isClosed) return 'Закрыт';
    if (isFull) return 'Команда набрана';
    return 'Открыт';
  }

  String get locationSummary =>
      deadline == null ? location : '$location · до $deadline';

  String get members => '$currentMembers/$maxMembers участника';

  Project copyWith({
    String? title,
    String? type,
    int? currentMembers,
    int? maxMembers,
    String? description,
    List<String>? skills,
    String? location,
    Object? deadline = _sentinel,
    String? status,
    Object? myApplicationId = _sentinel,
    Object? myApplicationStatus = _sentinel,
  }) =>
      Project(
        id: id,
        ownerId: ownerId,
        title: title ?? this.title,
        type: type ?? this.type,
        author: author,
        currentMembers: currentMembers ?? this.currentMembers,
        maxMembers: maxMembers ?? this.maxMembers,
        description: description ?? this.description,
        skills: skills ?? this.skills,
        location: location ?? this.location,
        deadline: identical(deadline, _sentinel)
            ? this.deadline
            : deadline as String?,
        status: status ?? this.status,
        myApplicationId: identical(myApplicationId, _sentinel)
            ? this.myApplicationId
            : myApplicationId as int?,
        myApplicationStatus: identical(myApplicationStatus, _sentinel)
            ? this.myApplicationStatus
            : myApplicationStatus as String?,
      );
}

const _sentinel = Object();
