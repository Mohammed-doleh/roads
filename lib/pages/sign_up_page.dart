// ignore_for_file: use_build_context_synchronously

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:roads/l10n/app_localizations.dart';
import 'package:roads/main.dart';
import 'package:roads/firebase_service.dart';
import 'package:roads/pages/log_in_page.dart';

class SignUpPage extends StatefulWidget {
  final void Function(Locale) setLocale;
  final void Function(ThemeMode) setThemeMode;
  final ThemeMode themeMode;
  const SignUpPage({
    super.key,
    required this.setLocale,
    required this.setThemeMode,
    required this.themeMode,
  });

  @override
  State<SignUpPage> createState() => _SignUpPageState();
}

class _SignUpPageState extends State<SignUpPage> {
  bool isPasswordHidden = true;
  bool isConfirmPasswordHidden = true;
  Icon passwordEyeIcon = Icon(CupertinoIcons.eye_slash);
  Icon confirmPasswordEyeIcon = Icon(CupertinoIcons.eye_slash);

  // Controllers for user input
  final TextEditingController emailController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();
  final TextEditingController confirmPasswordController =
      TextEditingController();
  final TextEditingController firstNameController = TextEditingController();
  final TextEditingController lastNameController = TextEditingController();

  void togglePasswordHidden() {
    setState(() {
      isPasswordHidden = !isPasswordHidden;
      passwordEyeIcon =
          isPasswordHidden
              ? Icon(CupertinoIcons.eye_slash)
              : Icon(CupertinoIcons.eye);
    });
  }

  void toggleConfirmPasswordHidden() {
    setState(() {
      isConfirmPasswordHidden = !isConfirmPasswordHidden;
      confirmPasswordEyeIcon =
          isConfirmPasswordHidden
              ? Icon(CupertinoIcons.eye_slash)
              : Icon(CupertinoIcons.eye);
    });
  }

  void showLoadingAndSuccess() async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder:
          (context) => Dialog(
            backgroundColor: Theme.of(context).cardColor,
            child: Padding(
              padding: const EdgeInsets.all(25),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(color: themeColor),
                  SizedBox(width: 30),
                  Text(
                    AppLocalizations.of(context)!.pleaseWait,
                    style: TextStyle(fontSize: 20),
                  ),
                ],
              ),
            ),
          ),
    );

    await Future.delayed(Duration(seconds: 2));
    Navigator.of(context).pop();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        width: 320,
        content: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              CupertinoIcons.check_mark_circled_solid,
              color: themeColor,
              size: 30,
            ),
            SizedBox(width: 10),
            Text(
              AppLocalizations.of(context)!.accountCreated,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
          ],
        ),
        backgroundColor: Theme.of(context).cardColor,
        behavior: SnackBarBehavior.floating,
        duration: Duration(seconds: 4),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );

    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        surfaceTintColor: Colors.transparent,
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        child: Container(
          height: MediaQuery.of(context).size.height,
          padding: EdgeInsets.only(bottom: 30),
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
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Center(
                child: Padding(
                  padding: const EdgeInsets.only(top: 80),
                  child: Image.asset('lib/images/logo.png', height: 100),
                ),
              ),
              Center(
                child: FractionallySizedBox(
                  widthFactor: 0.9,
                  child: Container(
                    padding: EdgeInsets.all(20),
                    height: 475,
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
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${AppLocalizations.of(context)!.name}:'),
                            Row(
                              children: [
                                Flexible(
                                  child: TextField(
                                    controller: firstNameController,
                                    keyboardAppearance:
                                        Theme.of(context).brightness,
                                    decoration: InputDecoration(
                                      hintText:
                                          AppLocalizations.of(
                                            context,
                                          )!.firstName,
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      filled: true,
                                      focusedBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(12),
                                        borderSide: BorderSide(
                                          color: themeColor,
                                          width: 2,
                                        ),
                                      ),
                                      enabledBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(12),
                                        borderSide: BorderSide(
                                          width: 0,
                                          color: Colors.transparent,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                SizedBox(width: 8),
                                Flexible(
                                  child: TextField(
                                    controller: lastNameController,
                                    keyboardAppearance:
                                        Theme.of(context).brightness,
                                    decoration: InputDecoration(
                                      hintText:
                                          AppLocalizations.of(
                                            context,
                                          )!.lastName,
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      filled: true,
                                      focusedBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(12),
                                        borderSide: BorderSide(
                                          color: themeColor,
                                          width: 2,
                                        ),
                                      ),
                                      enabledBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(12),
                                        borderSide: BorderSide(
                                          width: 0,
                                          color: Colors.transparent,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${AppLocalizations.of(context)!.email}:'),
                            TextField(
                              controller: emailController,
                              keyboardType: TextInputType.emailAddress,
                              keyboardAppearance: Theme.of(context).brightness,
                              decoration: InputDecoration(
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                filled: true,
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(
                                    color: themeColor,
                                    width: 2,
                                  ),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(
                                    width: 0,
                                    color: Colors.transparent,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${AppLocalizations.of(context)!.password}:'),
                            TextField(
                              controller: passwordController,
                              obscureText: isPasswordHidden,
                              keyboardAppearance: Theme.of(context).brightness,
                              decoration: InputDecoration(
                                suffixIcon: IconButton(
                                  icon: passwordEyeIcon,
                                  onPressed: togglePasswordHidden,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                filled: true,
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(
                                    color: themeColor,
                                    width: 2,
                                  ),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(
                                    width: 0,
                                    color: Colors.transparent,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${AppLocalizations.of(context)!.confirmPassword}:',
                            ),
                            TextField(
                              controller: confirmPasswordController,
                              obscureText: isConfirmPasswordHidden,
                              keyboardAppearance: Theme.of(context).brightness,
                              decoration: InputDecoration(
                                suffixIcon: IconButton(
                                  icon: confirmPasswordEyeIcon,
                                  onPressed: toggleConfirmPasswordHidden,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                filled: true,
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(
                                    color: themeColor,
                                    width: 2,
                                  ),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(
                                    width: 0,
                                    color: Colors.transparent,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        GestureDetector(
                          onTap: () async {
                            String fullName =
                                '${firstNameController.text} ${lastNameController.text}';
                            if (passwordController.text !=
                                confirmPasswordController.text) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('passwordsDoNotMatch')),
                              );
                              return;
                            }
                            if (passwordController.text.length < 6) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('passwordTooShort')),
                              );
                              return;
                            }

                            showDialog(
                              context: context,
                              barrierDismissible: false,
                              builder:
                                  (_) => Center(
                                    child: CircularProgressIndicator(
                                      color: themeColor,
                                    ),
                                  ),
                            );

                            bool success = await signUpUser(
                              emailController.text,
                              passwordController.text,
                              fullName,
                            );

                            Navigator.of(context).pop();

                            if (success) {
                              showLoadingAndSuccess();
                            } else {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('signUpFailed')),
                              );
                            }
                          },
                          child: Center(
                            child: Container(
                              width: 200,
                              margin: EdgeInsets.only(top: 10),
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
                                    AppLocalizations.of(context)!.signUp,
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
                    bool success = await signUpWithGoogle(context);
                    if (success) {
                      Navigator.of(context).pushReplacement(
                        MaterialPageRoute(
                          builder:
                              (context) => LogInPage(
                                setLocale: widget.setLocale,
                                setThemeMode: widget.setThemeMode,
                                themeMode: widget.themeMode,
                              ),
                        ),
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
                            AppLocalizations.of(context)!.signUpWithGoogle,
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
            ],
          ),
        ),
      ),
    );
  }
}
