import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:roads/l10n/app_localizations.dart';
import 'package:roads/main.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:roads/firebase_service.dart';

class LogInPage extends StatefulWidget {
  final void Function(Locale) setLocale;
  final void Function(ThemeMode) setThemeMode;
  final ThemeMode themeMode;
  const LogInPage({
    super.key,
    required this.setLocale,
    required this.setThemeMode,
    required this.themeMode,
  });

  @override
  State<LogInPage> createState() => _LogInPageState();
}

class _LogInPageState extends State<LogInPage> {
  bool isTextHidden = true;
  bool isChecked = false;
  Icon eyeIcon = Icon(CupertinoIcons.eye_slash);
  TextEditingController emailController = TextEditingController();
  TextEditingController passwordController = TextEditingController();

  void toggleHidden() {
    setState(() {
      isTextHidden = !isTextHidden;
      eyeIcon = Icon(
        isTextHidden ? CupertinoIcons.eye_slash : CupertinoIcons.eye,
      );
    });
  }

  @override
  void initState() {
    super.initState();

    checkRememberMe();
    _loadRememberedUser();
    _autoLoginGoogle();
  }

  void saveRememberMe(bool value, String email, String password) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('remember_me', value);
    await prefs.setString('remembered_email', value ? email : '');
    await prefs.setString('remembered_password', value ? password : '');
  }

  void checkRememberMe() async {
    final prefs = await SharedPreferences.getInstance();
    bool rememberMe = prefs.getBool('remember_me') ?? false;
    String email = prefs.getString('remembered_email') ?? '';

    if (rememberMe && email.isNotEmpty) {
      // Optional: Auto login or fill UI
    }
  }

  void _loadRememberedUser() async {
    final prefs = await SharedPreferences.getInstance();
    bool rememberMe = prefs.getBool('remember_me') ?? false;
    String email = prefs.getString('remembered_email') ?? '';
    String password = prefs.getString('remembered_password') ?? '';
    if (rememberMe && email.isNotEmpty && password.isNotEmpty) {
      setState(() {
        isChecked = true;
        emailController.text = email;
        passwordController.text = password;
      });
      await Future.delayed(Duration(milliseconds: 100));
      bool success = await signInUser(email, password);
      if (success) Navigator.pushNamed(context, '/mapPage');
    }
  }

  void _autoLoginGoogle() async {
    final prefs = await SharedPreferences.getInstance();
    bool rememberGoogle = prefs.getBool('remember_me_google') ?? false;
    if (rememberGoogle) {
      final userCredential = await signInWithGoogle();
      if (userCredential != null) {
        Navigator.pushNamed(context, '/mapPage');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(backgroundColor: Colors.transparent),
      body: SingleChildScrollView(
        child: Container(
          height: MediaQuery.of(context).size.height,
          padding: EdgeInsets.only(bottom: 20),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                Colors.blue.shade600,
                Colors.blue.shade800,
                Colors.indigo.shade900,
              ],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Center(
                child: Padding(
                  padding: const EdgeInsets.only(top: 80),
                  child: Image.asset('lib/images/logo.png', height: 100),
                ),
              ),
              SizedBox(height: 20),
              Center(
                child: FractionallySizedBox(
                  widthFactor: 0.9,
                  child: Container(
                    padding: EdgeInsets.symmetric(vertical: 25, horizontal: 20),
                    height: 300,
                    decoration: BoxDecoration(
                      color: Theme.of(context).cardColor,
                      borderRadius: BorderRadius.circular(30),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withAlpha(100),
                          blurRadius: 10,
                          offset: Offset(2, 3),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        TextField(
                          controller: emailController,
                          keyboardAppearance: Theme.of(context).brightness,
                          decoration: InputDecoration(
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(
                                color: themeColor,
                                width: 2,
                              ),
                            ),
                            prefixIcon: Icon(Icons.person_outline, size: 30),
                            hintText: AppLocalizations.of(context)!.email,
                            hintStyle: TextStyle(color: Colors.grey),
                            enabledBorder: OutlineInputBorder(
                              borderSide: BorderSide(
                                width: 0,
                                color: Colors.transparent,
                              ),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            filled: true,
                          ),
                        ),
                        TextField(
                          controller: passwordController,
                          keyboardAppearance: Theme.of(context).brightness,
                          obscureText: isTextHidden,
                          decoration: InputDecoration(
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(
                                color: themeColor,
                                width: 2,
                              ),
                            ),
                            prefixIcon: Icon(Icons.lock_outline, size: 30),
                            suffixIcon: IconButton(
                              icon: eyeIcon,
                              onPressed: toggleHidden,
                            ),
                            hintText: AppLocalizations.of(context)!.password,
                            hintStyle: TextStyle(color: Colors.grey),
                            enabledBorder: OutlineInputBorder(
                              borderSide: BorderSide(
                                width: 0,
                                color: Colors.transparent,
                              ),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            filled: true,
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: GestureDetector(
                            onTap: () {
                              Navigator.pushNamed(
                                context,
                                '/forgotPasswordPage',
                              );
                            },
                            child: Text(
                              AppLocalizations.of(context)!.forgotPassword,
                              style: TextStyle(fontSize: 11),
                            ),
                          ),
                        ),
                        Row(
                          children: [
                            Checkbox(
                              value: isChecked,
                              onChanged: (bool? value) {
                                setState(() {
                                  isChecked = value!;
                                });
                              },
                            ),
                            Text(
                              AppLocalizations.of(context)!.rememberMe,
                              style: TextStyle(fontSize: 14),
                            ),
                          ],
                        ),
                        Center(
                          child: GestureDetector(
                            onTap: () async {
                              try {
                                bool success = await signInUser(
                                  emailController.text,
                                  passwordController.text,
                                );
                                if (success) {
                                  saveRememberMe(
                                    isChecked,
                                    emailController.text,
                                    passwordController.text,
                                  );

                                  Navigator.pushNamed(context, '/mapPage');
                                } else {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'Login failed. Please try again.',
                                      ),
                                    ),
                                  );
                                }
                              } catch (_) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'An error occurred. Please try again.',
                                    ),
                                  ),
                                );
                              }
                            },
                            child: Container(
                              width: 200,
                              decoration: BoxDecoration(
                                color: themeColor,
                                borderRadius: BorderRadius.circular(15),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.grey.shade900.withAlpha(100),
                                    blurRadius: 12,
                                    offset: Offset(2, 4),
                                  ),
                                ],
                              ),
                              child: Center(
                                child: Padding(
                                  padding: const EdgeInsets.all(4),
                                  child: Text(
                                    AppLocalizations.of(context)!.logIn,
                                    style: TextStyle(
                                      fontSize: 22,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: Divider(color: themeColor, endIndent: 5, indent: 60),
                  ),
                  Text(
                    AppLocalizations.of(context)!.or,
                    style: TextStyle(
                      color: Colors.grey.shade200,
                      fontSize: 20,
                      fontWeight: FontWeight.w300,
                    ),
                  ),
                  Expanded(
                    child: Divider(color: themeColor, indent: 5, endIndent: 60),
                  ),
                ],
              ),
              Center(
                child: GestureDetector(
                  onTap: () async {
                    final userCredential = await signInWithGoogle();
                    if (userCredential != null) {
                      final prefs = await SharedPreferences.getInstance();
                      await prefs.setBool(
                        'remember_me_google',
                        true,
                      ); // Always remember Google
                      await prefs.setBool(
                        'remember_me',
                        true,
                      ); // For unified logic
                      await prefs.setString('remembered_email', '');
                      await prefs.setString('remembered_password', '');

                      Navigator.pushNamed(context, '/mapPage');
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Google sign-in failed.')),
                      );
                    }
                  },
                  child: Container(
                    height: 50,
                    width: 300,
                    decoration: BoxDecoration(
                      color: themeColor,
                      borderRadius: BorderRadius.circular(15),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withAlpha(100),
                          blurRadius: 4,
                          offset: Offset(3, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Image(
                          image: AssetImage('lib/images/google.png'),
                          height: 25,
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: Text(
                            AppLocalizations.of(context)!.logInWithGoogle,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: isArabic ? 16 : 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Row(
                spacing: 5,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    AppLocalizations.of(context)!.dontHaveAccount,
                    style: TextStyle(color: Colors.white),
                  ),
                  GestureDetector(
                    onTap: () {
                      Navigator.pushNamed(context, '/signUpPage');
                    },
                    child: Text(
                      AppLocalizations.of(context)!.signUp,
                      style: TextStyle(
                        color: Colors.lightBlue,
                        decoration: TextDecoration.underline,
                        decorationColor: Colors.lightBlue,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
