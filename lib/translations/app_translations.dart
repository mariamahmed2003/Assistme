class AppTranslations {
  static Map<String, Map<String, String>> translations = {
    'en': {
      // Navigation & Common
      'app_name': 'My App',
      'settings': 'Settings',
      'home': 'Home',
      'profile': 'Profile',
      'back': 'Back',
      'save': 'Save',
      'cancel': 'Cancel',
      'ok': 'OK',
      'yes': 'Yes',
      'no': 'No',
      'loading': 'Loading...',
      'error': 'Error',
      'success': 'Success',

      // Language Screen
      'language': 'Language',
      'current_language': 'Current Language',
      'available_languages': 'Available Languages',
      'language_changed': 'Language changed to',
      'restart_app': 'Please restart the app to apply changes',

      // Add your app's specific translations here
      'welcome': 'Welcome',
      'login': 'Login',
      'logout': 'Logout',
      'email': 'Email',
      'password': 'Password',
      'forgot_password': 'Forgot Password?',
      'sign_up': 'Sign Up',
      'dashboard': 'Dashboard',
      'notifications': 'Notifications',
      'messages': 'Messages',
      'search': 'Search',
    },

    'es': {
      // Navigation & Common
      'app_name': 'Mi Aplicación',
      'settings': 'Configuración',
      'home': 'Inicio',
      'profile': 'Perfil',
      'back': 'Volver',
      'save': 'Guardar',
      'cancel': 'Cancelar',
      'ok': 'OK',
      'yes': 'Sí',
      'no': 'No',
      'loading': 'Cargando...',
      'error': 'Error',
      'success': 'Éxito',

      // Language Screen
      'language': 'Idioma',
      'current_language': 'Idioma Actual',
      'available_languages': 'Idiomas Disponibles',
      'language_changed': 'Idioma cambiado a',
      'restart_app':
          'Por favor reinicie la aplicación para aplicar los cambios',

      // Add your app's specific translations here
      'welcome': 'Bienvenido',
      'login': 'Iniciar Sesión',
      'logout': 'Cerrar Sesión',
      'email': 'Correo Electrónico',
      'password': 'Contraseña',
      'forgot_password': '¿Olvidaste tu Contraseña?',
      'sign_up': 'Registrarse',
      'dashboard': 'Panel',
      'notifications': 'Notificaciones',
      'messages': 'Mensajes',
      'search': 'Buscar',
    },

    'fr': {
      // Navigation & Common
      'app_name': 'Mon Application',
      'settings': 'Paramètres',
      'home': 'Accueil',
      'profile': 'Profil',
      'back': 'Retour',
      'save': 'Enregistrer',
      'cancel': 'Annuler',
      'ok': 'OK',
      'yes': 'Oui',
      'no': 'Non',
      'loading': 'Chargement...',
      'error': 'Erreur',
      'success': 'Succès',

      // Language Screen
      'language': 'Langue',
      'current_language': 'Langue Actuelle',
      'available_languages': 'Langues Disponibles',
      'language_changed': 'Langue changée en',
      'restart_app':
          'Veuillez redémarrer l\'application pour appliquer les modifications',

      // Add your app's specific translations here
      'welcome': 'Bienvenue',
      'login': 'Connexion',
      'logout': 'Déconnexion',
      'email': 'Email',
      'password': 'Mot de passe',
      'forgot_password': 'Mot de passe oublié?',
      'sign_up': 'S\'inscrire',
      'dashboard': 'Tableau de bord',
      'notifications': 'Notifications',
      'messages': 'Messages',
      'search': 'Rechercher',
    },

    'ar': {
      // Navigation & Common
      'app_name': 'تطبيقي',
      'settings': 'الإعدادات',
      'home': 'الرئيسية',
      'profile': 'الملف الشخصي',
      'back': 'رجوع',
      'save': 'حفظ',
      'cancel': 'إلغاء',
      'ok': 'موافق',
      'yes': 'نعم',
      'no': 'لا',
      'loading': 'جاري التحميل...',
      'error': 'خطأ',
      'success': 'نجاح',

      // Language Screen
      'language': 'اللغة',
      'current_language': 'اللغة الحالية',
      'available_languages': 'اللغات المتاحة',
      'language_changed': 'تم تغيير اللغة إلى',
      'restart_app': 'يرجى إعادة تشغيل التطبيق لتطبيق التغييرات',

      // Add your app's specific translations here
      'welcome': 'مرحبا',
      'login': 'تسجيل الدخول',
      'logout': 'تسجيل الخروج',
      'email': 'البريد الإلكتروني',
      'password': 'كلمة المرور',
      'forgot_password': 'نسيت كلمة المرور؟',
      'sign_up': 'إنشاء حساب',
      'dashboard': 'لوحة التحكم',
      'notifications': 'الإشعارات',
      'messages': 'الرسائل',
      'search': 'بحث',
    },

    // Add more languages following the same pattern
    'de': {
      'app_name': 'Meine App',
      'settings': 'Einstellungen',
      'home': 'Startseite',
      'language': 'Sprache',
      'current_language': 'Aktuelle Sprache',
      'available_languages': 'Verfügbare Sprachen',
      // Add all translations...
    },
  };

  static String get(String key, String languageCode) {
    return translations[languageCode]?[key] ?? translations['en']![key] ?? key;
  }
}
