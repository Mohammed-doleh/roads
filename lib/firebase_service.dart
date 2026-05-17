import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:roads/firebase_options.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'dart:async';

Future<void> initializeFirebase() async {
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform, // recommended
  );
}

Future<bool> signInUser(String email, String password) async {
  try {
    await FirebaseAuth.instance.signInWithEmailAndPassword(
      email: email,
      password: password,
    );
    return true;
  } on FirebaseAuthException catch (e) {
    print('❌ Login failed: ${e.message}');
    return false;
  }
}

// ****  Sing up ****

Future<bool> signUpUser(String email, String password, String username) async {
  try {
    // Sign up the user
    UserCredential userCredential = await FirebaseAuth.instance
        .createUserWithEmailAndPassword(email: email, password: password);

    String uid = userCredential.user!.uid;

    // Store the username in Firestore
    await FirebaseFirestore.instance.collection('users').doc(uid).set({
      'username': username,
      'email': email,
    });

    print('User registered with username!');
    return true;
  } catch (e) {
    print('Error: $e');
    return false;
  }
}

Future<bool> signUpWithGoogle(BuildContext context) async {
  try {
    final GoogleSignIn googleSignIn = GoogleSignIn();
    final FirebaseAuth auth = FirebaseAuth.instance;

    final GoogleSignInAccount? googleUser = await googleSignIn.signIn();
    if (googleUser == null) {
      print('Google sign-in canceled by user.');
      return false;
    }

    final GoogleSignInAuthentication googleAuth =
        await googleUser.authentication;

    final AuthCredential credential = GoogleAuthProvider.credential(
      accessToken: googleAuth.accessToken,
      idToken: googleAuth.idToken,
    );

    final UserCredential userCredential = await auth.signInWithCredential(
      credential,
    );
    final User? user = userCredential.user;

    if (user == null) {
      print('No user returned from Google sign-in.');
      return false;
    }

    // Check if user already exists in Firestore
    final userDoc =
        await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .get();
    if (userDoc.exists) {
      // User already exists
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('User already exists. Please log in.')),
      );
      await auth.signOut();
      await googleSignIn.signOut();
      return false;
    }

    // New user, create Firestore document
    await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
      'name': user.displayName,
      'email': user.email,
    });

    print('New user signed up: ${user.email}');
    return true;
  } catch (e) {
    print('Error during Google sign-up: $e');
    return false;
  }
}

Future<UserCredential?> signInWithGoogle() async {
  try {
    // Trigger the authentication flow
    final GoogleSignInAccount? googleUser = await GoogleSignIn().signIn();
    

    // Abort if the user cancels the login
    if (googleUser == null) {
      print('❌ Google Sign-In canceled by user.');
      return null;
    }

    // Obtain the auth details from the request
    final GoogleSignInAuthentication googleAuth =
        await googleUser.authentication;

    // Create a new credential
    final credential = GoogleAuthProvider.credential(
      accessToken: googleAuth.accessToken,
      idToken: googleAuth.idToken,
    );

    // Sign in to Firebase with the credential
    UserCredential userCredential = await FirebaseAuth.instance
        .signInWithCredential(credential);

    print("✅ Logged in as: ${userCredential.user?.email}");
    return userCredential;
  } catch (e) {
    print("❌ Error during Google Sign-In: $e");
    return null;
  }
}

Future<void> signOutUser() async {
  try {
    await FirebaseAuth.instance.signOut();
    print('User signed out successfully.');
  } catch (e) {
    print('Error signing out: $e');
  }
}

Future<void> sendPasswordResetEmail(String email) async {
  try {
    await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
    print('Password reset email sent to $email');
  } on FirebaseAuthException catch (e) {
    if (e.code == 'user-not-found') {
      print('No user found for that email.');
    } else {
      print('Failed to send reset email: ${e.message}');
    }
  } catch (e) {
    print('Unexpected error: $e');
  }
}

Future<void> logout() async {
  try {
    // Sign out from Google (if used)
    await GoogleSignIn().signOut();

    // Sign out from Firebase
    await FirebaseAuth.instance.signOut();

    print('User successfully logged out.');
  } catch (e) {
    print('Logout failed: $e');
  }
}

Future<String> getNameFromEmailInFirestore() async {
  final email = FirebaseAuth.instance.currentUser?.email;
  if (email == null) {
    print("❌ No logged-in user.");
    return "";
  }

  final querySnapshot =
      await FirebaseFirestore.instance
          .collection('users')
          .where('email', isEqualTo: email)
          .get();

  if (querySnapshot.docs.isNotEmpty) {
    String name = querySnapshot.docs.first.data()['name'];
    return name;
  } else {
    print("❌ No user found with email: $email");
    return "No Name";
  }
}

Future<void> updateCurrentUserName(String newName) async {
  try {
    // Get the current signed-in user
    final user = FirebaseAuth.instance.currentUser;
    final id = user?.uid;
    if (user != null) {
      // Reference to Firestore document using email as the document ID
      final docRef = FirebaseFirestore.instance.collection('users').doc(id);

      // Update the name field
      await docRef.update({'name': newName});

      print('User name updated successfully');
    } else {
      print('No user is currently signed in.');
    }
  } catch (e) {
    print('Error updating name: $e');
  }
}
