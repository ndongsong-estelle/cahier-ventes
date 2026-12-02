import 'strings.dart';

/// Textes : account.
extension SAccount on S {
  String get noNetwork => t(
    'Il faut internet pour ouvrir votre compte. Réessayez quand vous avez du réseau.',
    'You need internet to continue. Try again when you have network.',
  );
  String get serverDown => t(
    'Le service est momentanément indisponible. Réessayez dans un instant.',
    'The service is temporarily unavailable. Try again in a moment.',
  );
  String get weakPin => t(
    'Choisissez un code plus difficile à deviner.',
    'Choose a code that is harder to guess.',
  );
  String get wrongPin =>
      t('Ce n\'est pas le bon code secret.', 'That is not the right PIN.');
  String get tooManyTries => t(
    'Trop d\'essais. Réessayez dans 15 minutes.',
    'Too many attempts. Try again in 15 minutes.',
  );
  String get invalidPhone =>
      t('Ce numéro ne semble pas correct.', 'This number does not look right.');
  String get phoneTaken => t(
    'Ce numéro a déjà un compte. Connectez-vous.',
    'This number already has an account. Please sign in.',
  );
  String get wrongCode => t(
    'Ce code ne marche pas. Vérifiez le SMS.',
    'This code does not work. Check the SMS.',
  );
  String get codeExpired => t(
    'Ce code a expiré. Demandez-en un nouveau.',
    'This code has expired. Request a new one.',
  );
  String get tooSoon => t(
    'Patientez une minute avant de demander un nouveau code.',
    'Please wait a minute before requesting a new code.',
  );
  String get noPin => t(
    'Ce compte n\'a pas de code secret. Contactez l\'aide sur WhatsApp.',
    'This account has no PIN. Contact support on WhatsApp.',
  );
  String get flowChanged => t(
    'La connexion a changé. Recommencez, s’il vous plaît.',
    'The sign-in method has changed. Please start again.',
  );
  String get genericError => t(
    'Un problème est survenu. Réessayez.',
    'Something went wrong. Please try again.',
  );
  String get welcome =>
      t('Vos ventes, sans tracas.', 'Your sales, hassle-free.');
  String get yourNumber => t('Votre numéro', 'Your number');
  String get noPinYet => t(
    'Ce compte n\'a pas encore de code secret. L\'aide vous en donne un sur WhatsApp.',
    'This account does not have a PIN yet. Support will give you one on WhatsApp.',
  );
  String supportNeedPin(String phone) => t(
    "Bonjour, j'ai besoin d'un code secret pour Sellam Now. Mon numéro : $phone",
    'Hello, I need a PIN for Sellam Now. My number: $phone',
  );
  String get contactSupport => t('Contacter l\'aide', 'Contact support');
  String get pinFourDigits =>
      t('Le code secret a 4 chiffres.', 'The PIN has 4 digits.');
  String get pinsDiffer =>
      t('Les deux codes ne sont pas pareils.', 'The two codes do not match.');
  String get createAccount => t('Créer mon compte', 'Create my account');
  String get pinProtects => t(
    'Le code secret protège votre magasin : sans lui, personne ne peut l’ouvrir avec votre numéro.',
    'Your PIN protects your shop: without it, nobody can open it with your number.',
  );
  String get choosePin =>
      t('Choisissez un code secret de 4 chiffres', 'Choose a 4-digit PIN');
  String get typeAgain => t('Tapez-le encore une fois', 'Type it again');
  String get dataSafe => t(
    'Vos articles, ventes et clients sont gardés en sécurité : vous ne perdez rien si vous changez de téléphone.',
    'Your products, sales and customers are kept safe: you lose nothing if you change phones.',
  );
  String get privacyPath => t('/confidentialite', '/en/privacy');
  String get learnMore => t('En savoir plus', 'Learn more');
  String get smsCodeTitle => t('Code reçu par SMS', 'Code received by SMS');
  String typeSmsCode(String phone) =>
      t('Tapez le code reçu au $phone', 'Type the code sent to $phone');
  String resendCode(int wait) => t(
    wait > 0 ? 'Renvoyer le code ($wait s)' : 'Renvoyer le code',
    wait > 0 ? 'Resend the code (${wait}s)' : 'Resend the code',
  );
  String get verifyWithWhatsapp =>
      t('Vérifier avec WhatsApp', 'Verify with WhatsApp');
  String get smsFallback => t(
    'Pas de WhatsApp ? Recevoir un code par SMS',
    'No WhatsApp? Get a code by SMS',
  );
  String get verificationExpired => t(
    'Le délai est dépassé. Recommencez la vérification.',
    'Time is up. Please start the verification again.',
  );
  String get verifyMyNumber => t('Vérifier mon numéro', 'Verify my number');
  String weWillVerify(String phone) =>
      t('Nous allons vérifier le $phone.', 'We are going to verify $phone.');
  String get whatsappHowTo => t(
    'Touchez le bouton : WhatsApp s’ouvre avec un message déjà écrit. Envoyez-le, puis revenez ici.',
    'Tap the button: WhatsApp opens with a message already written. Send it, then come back here.',
  );
  String get waitingForMessage =>
      t('En attente de votre message…', 'Waiting for your message…');
  String get forgotPin => t('Code oublié ?', 'Forgot your PIN?');
  String supportForgotPin(String phone) => t(
    "Bonjour, j'ai oublié mon code secret Sellam Now. Mon numéro : $phone",
    'Hello, I forgot my Sellam Now PIN. My number: $phone',
  );
  String get signIn => t('Se connecter', 'Sign in');
  String get helloTypePin =>
      t('Bonjour ! Tapez votre code secret', 'Hello! Type your PIN');
  String get pin => t('Code secret', 'PIN');
  String get chooseNewPinWhy => t(
    'Choisissez un code secret : il sera demandé pour ouvrir votre magasin sur un autre téléphone.',
    'Choose a PIN: it will be asked for to open your shop on another phone.',
  );
  String get chooseNewPin =>
      t('Choisissez un nouveau code secret', 'Choose a new PIN');
  String get otherPhone => t(
    'Votre compte est ouvert sur un autre téléphone.',
    'Your account is open on another phone.',
  );
}
