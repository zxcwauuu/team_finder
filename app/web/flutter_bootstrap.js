{{flutter_js}}
{{flutter_build_config}}

_flutter.loader.load({
  config: {
    canvasKitBaseUrl: 'canvaskit/',
  },
  onEntrypointLoaded: async function (engineInitializer) {
    const appRunner = await engineInitializer.initializeEngine();
    document.getElementById('tf-boot')?.remove();
    await appRunner.runApp();
  },
}).catch(function () {
  const boot = document.getElementById('tf-boot');
  if (boot) {
    boot.textContent = 'Не удалось загрузить TeamFinder. Обнови страницу.';
  }
});
