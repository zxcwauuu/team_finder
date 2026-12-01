class Project {
  const Project({
    required this.id,
    required this.title,
    required this.type,
    required this.author,
    required this.members,
    required this.description,
    required this.skills,
    required this.location,
    this.ownerId,
  });

  factory Project.fromJson(Map<String, dynamic> json) {
    return Project(
      id: json['id'] as int,
      ownerId: json['ownerId'] as int?,
      title: json['title'] as String,
      type: json['type'] as String,
      author: json['author'] as String,
      members: '${json['currentMembers']}/${json['maxMembers']} участника',
      description: json['description'] as String,
      skills: List<String>.from(json['skills'] as List<dynamic>),
      location: json['deadline'] == null
          ? json['location'] as String
          : '${json['location']} · до ${json['deadline']}',
    );
  }

  final int id;
  final int? ownerId;
  final String title;
  final String type;
  final String author;
  final String members;
  final String description;
  final List<String> skills;
  final String location;
}
