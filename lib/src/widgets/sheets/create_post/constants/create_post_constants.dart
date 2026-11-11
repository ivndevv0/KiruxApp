class CreatePostConstants {
  static const int maxChars = 500;

  static const List<String> popularTags = [
    '#Kirux',
    '#General',
    '#Tecnología',
    '#Navidad',
    '#Gaming',
    '#Música',
    '#Dev',
    '#Opinión',
    '#Arte',
    '#Memes',
  ];

  static const List<String> quickEmojis = [
    '🔥',
    '✨',
    '❤️',
    '😂',
    '🚀',
    '💡',
    '👏',
    '🎉',
    '🎄',
    '🎃',
    '👀',
    '💯',
    '🎮',
    '☕',
    '💀',
  ];

  static const Map<String, List<Map<String, String>>> feelingsCategories = {
    '💖 Emociones': [
      {'emoji': '😊', 'label': 'Feliz'},
      {'emoji': '🔥', 'label': 'Con energía'},
      {'emoji': '✨', 'label': 'Inspirado'},
      {'emoji': '🥰', 'label': 'Enamorado'},
      {'emoji': '🤔', 'label': 'Pensativo'},
      {'emoji': '⚡', 'label': 'Épico'},
      {'emoji': '🙏', 'label': 'Agradecido'},
      {'emoji': '😌', 'label': 'Relajado'},
      {'emoji': '😴', 'label': 'Cansado'},
      {'emoji': '🤯', 'label': 'Impactado'},
      {'emoji': '🏆', 'label': 'Triunfador'},
      {'emoji': '💪', 'label': 'Motivado'},
    ],
    '🚀 Actividades': [
      {'emoji': '💻', 'label': 'Programando'},
      {'emoji': '🎧', 'label': 'Escuchando música'},
      {'emoji': '🎮', 'label': 'Jugando'},
      {'emoji': '☕', 'label': 'Tomando café'},
      {'emoji': '🍕', 'label': 'Comiendo'},
      {'emoji': '🚀', 'label': 'Productivo'},
      {'emoji': '🏋️', 'label': 'Entrenando'},
      {'emoji': '📚', 'label': 'Estudiando / Leyendo'},
      {'emoji': '✈️', 'label': 'Viajando'},
      {'emoji': '🎬', 'label': 'Viendo películas'},
      {'emoji': '💼', 'label': 'Trabajando'},
      {'emoji': '🎨', 'label': 'Diseñando'},
    ],
    '🎉 Festividades & Fiestas': [
      {'emoji': '🎄', 'label': 'Modo Navidad'},
      {'emoji': '🎃', 'label': 'Halloween Spooky'},
      {'emoji': '💖', 'label': 'San Valentín'},
      {'emoji': '🎆', 'label': 'Año Nuevo'},
      {'emoji': '🎂', 'label': 'Celebrando Cumpleaños'},
      {'emoji': '🎉', 'label': 'De Fiesta'},
      {'emoji': '🏖️', 'label': 'Modo Vacaciones'},
      {'emoji': '🎭', 'label': 'Modo Carnaval'},
      {'emoji': '🌸', 'label': 'Primavera'},
      {'emoji': '💀', 'label': 'Día de Muertos'},
    ],
  };
}
