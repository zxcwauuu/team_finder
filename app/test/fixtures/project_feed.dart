import 'package:http/http.dart' as http;

Future<http.Response> respondWithProjects(http.Request request) async {
  return http.Response(
    request.url.path == '/api/projects'
        ? '''
          [{"id":1,"ownerId":7,"title":"EcoTrack — умный город","type":"Хакатон · 3 дня",
            "author":"Мария К.","currentMembers":2,"maxMembers":4,
            "description":"Создаём сервис для отслеживания экологичных привычек жителей города.",
            "skills":["Flutter","UI/UX","Python"],"location":"Москва","deadline":"18 мая"},
           {"id":2,"ownerId":9,"title":"StudyBuddy","type":"Pet-проект",
            "author":"Илья П.","currentMembers":1,"maxMembers":3,
            "description":"Приложение для совместной учёбы.",
            "skills":["Backend","Дизайн"],"location":"Онлайн"}]
          '''
        : '[]',
    200,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );
}
