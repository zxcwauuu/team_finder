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

  static const demoProjects = [
    Project(
      id: 1,
      title: 'EcoTrack — умный город',
      type: 'Хакатон · 3 дня',
      author: 'Мария К.',
      members: '2/4 участника',
      description:
          'Создаём сервис для отслеживания экологичных привычек жителей города.',
      skills: ['Flutter', 'UI/UX', 'Python'],
      location: 'Москва · до 18 мая',
    ),
    Project(
      id: 2,
      title: 'StudyBuddy',
      type: 'Pet-проект',
      author: 'Илья П.',
      members: '1/3 участника',
      description:
          'Приложение, которое помогает находить партнёров для совместной учёбы.',
      skills: ['Backend', 'Дизайн'],
      location: 'Онлайн · без дедлайна',
    ),
  ];
}
