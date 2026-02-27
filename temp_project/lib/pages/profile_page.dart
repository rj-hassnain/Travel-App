import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:crypto/crypto.dart';
import 'dart:convert';
import 'dart:io';
import 'login_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final _firestore = FirebaseFirestore.instance;

  bool isLoading = true;
  String userName = "";
  String userEmail = "";
  String userBio = "";
  String userPhotoUrl = "";
  int favoritesCount = 0;
  int tripsCount = 0;
  int reviewsCount = 0;
  final ImagePicker _picker = ImagePicker();
  bool isUploadingImage = false;

  // Force image refresh
  String _imageUrlWithTimestamp = "";

  @override
  void initState() {
    super.initState();
    _checkUserSession();
  }

  Future<void> _checkUserSession() async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      String? userId = prefs.getString('userId');

      if (userId == null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          Navigator.pushAndRemoveUntil(
            context,
            MaterialPageRoute(builder: (_) => LoginPage()),
            (route) => false,
          );
        });
      } else {
        _loadUserData();
      }
    } catch (e) {
      print("Error checking user session: $e");
    }
  }

  Future<void> _loadUserData() async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      String? userId = prefs.getString('userId');

      if (userId != null) {
        DocumentSnapshot userDoc = await _firestore
            .collection('users')
            .doc(userId)
            .get();

        if (userDoc.exists) {
          Map<String, dynamic> userData =
              userDoc.data() as Map<String, dynamic>;

          List favorites = userData['favoriteDestinations'] ?? [];

          QuerySnapshot tripsSnapshot = await _firestore
              .collection('trips')
              .where('userId', isEqualTo: userId)
              .get();

          QuerySnapshot reviewsSnapshot = await _firestore
              .collection('reviews')
              .where('userId', isEqualTo: userId)
              .get();

          setState(() {
            userName = userData['name'] ?? "User";
            userEmail = userData['email'] ?? "";
            userBio = userData['bio'] ?? "";
            userPhotoUrl = userData['photoUrl'] ?? "";
            // Add timestamp to force refresh
            _imageUrlWithTimestamp = userPhotoUrl.isNotEmpty
                ? "$userPhotoUrl?t=${DateTime.now().millisecondsSinceEpoch}"
                : "";
            favoritesCount = favorites.length;
            tripsCount = tripsSnapshot.docs.length;
            reviewsCount = reviewsSnapshot.docs.length;
            isLoading = false;
          });
        }
      }
    } catch (e) {
      print("Error loading user data: $e");
      setState(() => isLoading = false);
    }
  }

  void _showEditProfileDialog() {
    final TextEditingController nameController = TextEditingController(
      text: userName,
    );
    final TextEditingController bioController = TextEditingController(
      text: userBio,
    );

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text("Edit Profile"),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                decoration: InputDecoration(
                  labelText: "Name",
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  prefixIcon: Icon(Icons.person),
                ),
              ),
              SizedBox(height: 15),
              TextField(
                controller: bioController,
                maxLines: 4,
                decoration: InputDecoration(
                  labelText: "Bio",
                  hintText: "Tell us about yourself...",
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  prefixIcon: Icon(Icons.info_outline),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text("Cancel"),
          ),
          ElevatedButton(
            onPressed: () async {
              if (nameController.text.isNotEmpty) {
                await _updateProfile(nameController.text, bioController.text);
                Navigator.pop(context);
              } else {
                Fluttertoast.showToast(msg: "Name cannot be empty");
              }
            },
            child: Text("Save"),
          ),
        ],
      ),
    );
  }

  Future<void> _updateProfile(String name, String bio) async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      String? userId = prefs.getString('userId');

      if (userId != null) {
        await _firestore.collection('users').doc(userId).update({
          'name': name,
          'bio': bio,
          'updatedAt': FieldValue.serverTimestamp(),
        });

        setState(() {
          userName = name;
          userBio = bio;
        });

        Fluttertoast.showToast(msg: "✅ Profile updated successfully!");
      }
    } catch (e) {
      print("Error updating profile: $e");
      Fluttertoast.showToast(msg: "Error: ${e.toString()}");
    }
  }

  void _showChangePasswordDialog() {
    final TextEditingController currentPasswordController =
        TextEditingController();
    final TextEditingController newPasswordController = TextEditingController();
    final TextEditingController confirmPasswordController =
        TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text("Change Password"),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: currentPasswordController,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: "Current Password",
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  prefixIcon: Icon(Icons.lock_outline),
                ),
              ),
              SizedBox(height: 15),
              TextField(
                controller: newPasswordController,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: "New Password",
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  prefixIcon: Icon(Icons.lock),
                ),
              ),
              SizedBox(height: 15),
              TextField(
                controller: confirmPasswordController,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: "Confirm New Password",
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  prefixIcon: Icon(Icons.lock),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text("Cancel"),
          ),
          ElevatedButton(
            onPressed: () async {
              if (newPasswordController.text !=
                  confirmPasswordController.text) {
                Fluttertoast.showToast(msg: "Passwords don't match");
                return;
              }
              if (newPasswordController.text.length < 6) {
                Fluttertoast.showToast(
                  msg: "Password must be at least 6 characters",
                );
                return;
              }
              await _changePassword(
                currentPasswordController.text,
                newPasswordController.text,
              );
              Navigator.pop(context);
            },
            child: Text("Change"),
          ),
        ],
      ),
    );
  }

  String _hashPassword(String password) {
    var bytes = utf8.encode(password);
    var digest = sha256.convert(bytes);
    return digest.toString();
  }

  Future<void> _changePassword(
    String currentPassword,
    String newPassword,
  ) async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      String? userId = prefs.getString('userId');

      if (userId == null) {
        Fluttertoast.showToast(msg: "User not found. Please login again.");
        return;
      }

      // Get user document
      DocumentSnapshot userDoc = await _firestore
          .collection('users')
          .doc(userId)
          .get();

      if (!userDoc.exists) {
        Fluttertoast.showToast(msg: "User not found");
        return;
      }

      Map<String, dynamic> userData = userDoc.data() as Map<String, dynamic>;
      String storedPassword = userData['password'];

      // Hash current password and verify
      String hashedCurrentPassword = _hashPassword(currentPassword);

      if (hashedCurrentPassword != storedPassword) {
        Fluttertoast.showToast(msg: "Current password is incorrect");
        return;
      }

      // Hash new password and update
      String hashedNewPassword = _hashPassword(newPassword);

      await _firestore.collection('users').doc(userId).update({
        'password': hashedNewPassword,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      Fluttertoast.showToast(msg: "🔒 Password changed successfully!");
    } catch (e) {
      print("Error changing password: $e");
      Fluttertoast.showToast(msg: "Error: ${e.toString()}");
    }
  }

  Future<void> _uploadProfilePicture() async {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text("Choose Photo Source"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!kIsWeb)
              ListTile(
                leading: Icon(Icons.camera_alt, color: Color(0xFF2575FC)),
                title: Text("Take Photo"),
                onTap: () {
                  Navigator.pop(context);
                  _pickAndUploadImage(ImageSource.camera);
                },
              ),
            ListTile(
              leading: Icon(Icons.photo_library, color: Color(0xFF2575FC)),
              title: Text("Choose from Gallery"),
              onTap: () {
                Navigator.pop(context);
                _pickAndUploadImage(ImageSource.gallery);
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text("Cancel"),
          ),
        ],
      ),
    );
  }

  Future<void> _pickAndUploadImage(ImageSource source) async {
    setState(() => isUploadingImage = true);

    try {
      // Pick image
      final XFile? image = await _picker.pickImage(
        source: source,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 75,
      );

      if (image == null) {
        setState(() => isUploadingImage = false);
        return;
      }

      // Show loading dialog
      if (!mounted) return;
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => WillPopScope(
          onWillPop: () async => false,
          child: AlertDialog(
            content: Row(
              children: [
                CircularProgressIndicator(),
                SizedBox(width: 20),
                Text("Uploading..."),
              ],
            ),
          ),
        ),
      );

      // Get user ID
      SharedPreferences prefs = await SharedPreferences.getInstance();
      String? userId = prefs.getString('userId');

      if (userId == null) {
        if (mounted) Navigator.pop(context);
        setState(() => isUploadingImage = false);
        Fluttertoast.showToast(msg: "User not found");
        return;
      }

      // Create unique filename
      String fileName = 'profile_$userId.jpg';

      // Get storage reference
      final storageRef = FirebaseStorage.instance
          .ref()
          .child('profile_pictures')
          .child(fileName);

      print('📤 Uploading to: profile_pictures/$fileName');

      // Upload based on platform
      TaskSnapshot snapshot;
      if (kIsWeb) {
        final bytes = await image.readAsBytes();
        snapshot = await storageRef.putData(
          bytes,
          SettableMetadata(contentType: 'image/jpeg'),
        );
      } else {
        File file = File(image.path);
        snapshot = await storageRef.putFile(
          file,
          SettableMetadata(contentType: 'image/jpeg'),
        );
      }

      // Get download URL
      String downloadUrl = await snapshot.ref.getDownloadURL();
      print('✅ Upload successful: $downloadUrl');

      // Update Firestore
      await _firestore.collection('users').doc(userId).update({
        'photoUrl': downloadUrl,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      // Close loading dialog
      if (mounted) Navigator.pop(context);

      // Update UI
      setState(() {
        userPhotoUrl = downloadUrl;
        _imageUrlWithTimestamp =
            "$downloadUrl?t=${DateTime.now().millisecondsSinceEpoch}";
        isUploadingImage = false;
      });

      Fluttertoast.showToast(msg: "✅ Profile picture updated!");
    } catch (e) {
      // Close loading dialog if open
      if (mounted && Navigator.canPop(context)) {
        Navigator.pop(context);
      }

      setState(() => isUploadingImage = false);

      print('❌ Upload Error: $e');
      Fluttertoast.showToast(
        msg: "Upload failed: ${e.toString()}",
        toastLength: Toast.LENGTH_LONG,
      );
    }
  }

  void _logout() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text("Logout"),
        content: Text("Are you sure you want to logout?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text("Cancel"),
          ),
          TextButton(
            onPressed: () async {
              SharedPreferences prefs = await SharedPreferences.getInstance();
              await prefs.clear();
              Navigator.pushAndRemoveUntil(
                context,
                MaterialPageRoute(builder: (_) => LoginPage()),
                (route) => false,
              );
            },
            child: Text("Logout", style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: isLoading
          ? Center(child: CircularProgressIndicator())
          : Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFF2575FC), Colors.white],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [0.0, 0.4],
                ),
              ),
              child: SafeArea(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      SizedBox(height: 20),
                      Container(
                        padding: EdgeInsets.all(20),
                        child: Column(
                          children: [
                            Stack(
                              children: [
                                CircleAvatar(
                                  radius: 60,
                                  backgroundColor: Colors.white,
                                  child: isUploadingImage
                                      ? CircularProgressIndicator(
                                          color: Color(0xFF2575FC),
                                        )
                                      : _imageUrlWithTimestamp.isNotEmpty
                                      ? ClipOval(
                                          child: Image.network(
                                            _imageUrlWithTimestamp,
                                            width: 110,
                                            height: 110,
                                            fit: BoxFit.cover,
                                            errorBuilder:
                                                (context, error, stack) =>
                                                    CircleAvatar(
                                                      radius: 55,
                                                      backgroundColor: Color(
                                                        0xFF6A11CB,
                                                      ),
                                                      child: Text(
                                                        userName.isNotEmpty
                                                            ? userName[0]
                                                                  .toUpperCase()
                                                            : "U",
                                                        style: TextStyle(
                                                          fontSize: 40,
                                                          color: Colors.white,
                                                          fontWeight:
                                                              FontWeight.bold,
                                                        ),
                                                      ),
                                                    ),
                                          ),
                                        )
                                      : CircleAvatar(
                                          radius: 55,
                                          backgroundColor: Color(0xFF6A11CB),
                                          child: Text(
                                            userName.isNotEmpty
                                                ? userName[0].toUpperCase()
                                                : "U",
                                            style: TextStyle(
                                              fontSize: 40,
                                              color: Colors.white,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                ),
                                Positioned(
                                  bottom: 0,
                                  right: 0,
                                  child: CircleAvatar(
                                    backgroundColor: Colors.white,
                                    radius: 20,
                                    child: IconButton(
                                      icon: Icon(
                                        Icons.camera_alt,
                                        size: 20,
                                        color: Color(0xFF2575FC),
                                      ),
                                      onPressed: isUploadingImage
                                          ? null
                                          : _uploadProfilePicture,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            SizedBox(height: 20),
                            Text(
                              userName,
                              style: TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.bold,
                                color: Color.fromARGB(255, 48, 107, 210),
                              ),
                            ),
                            SizedBox(height: 5),
                            Text(
                              userEmail,
                              style: TextStyle(
                                fontSize: 16,
                                color: Color.fromARGB(255, 48, 107, 210),
                              ),
                            ),
                            if (userBio.isNotEmpty) ...[
                              SizedBox(height: 15),
                              Container(
                                padding: EdgeInsets.all(15),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.2),
                                  borderRadius: BorderRadius.circular(15),
                                ),
                                child: Text(
                                  userBio,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: Color.fromARGB(255, 48, 107, 210),
                                  ),
                                ),
                              ),
                            ],
                            SizedBox(height: 20),
                            ElevatedButton.icon(
                              onPressed: _showEditProfileDialog,
                              icon: Icon(Icons.edit),
                              label: Text("Edit Profile"),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.white,
                                foregroundColor: Color(0xFF2575FC),
                                padding: EdgeInsets.symmetric(
                                  horizontal: 30,
                                  vertical: 12,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(25),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: EdgeInsets.all(20),
                        child: Row(
                          children: [
                            Expanded(
                              child: _buildStatCard(
                                "Favorites",
                                favoritesCount,
                                Icons.favorite,
                              ),
                            ),
                            SizedBox(width: 15),
                            Expanded(
                              child: _buildStatCard(
                                "Trips",
                                tripsCount,
                                Icons.luggage,
                              ),
                            ),
                            SizedBox(width: 15),
                            Expanded(
                              child: _buildStatCard(
                                "Reviews",
                                reviewsCount,
                                Icons.rate_review,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        margin: EdgeInsets.symmetric(horizontal: 20),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(15),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.05),
                              blurRadius: 10,
                              offset: Offset(0, 5),
                            ),
                          ],
                        ),
                        child: Column(
                          children: [
                            _buildMenuItem(
                              Icons.lock_outline,
                              "Change Password",
                              _showChangePasswordDialog,
                            ),
                            Divider(height: 1),
                            _buildMenuItem(
                              Icons.info_outline,
                              "About",
                              _showAboutDialog,
                            ),
                          ],
                        ),
                      ),
                      SizedBox(height: 20),
                      Container(
                        margin: EdgeInsets.symmetric(horizontal: 20),
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: _logout,
                          icon: Icon(Icons.logout),
                          label: Text("Logout"),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.red,
                            foregroundColor: Colors.white,
                            padding: EdgeInsets.symmetric(vertical: 15),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(15),
                            ),
                          ),
                        ),
                      ),
                      SizedBox(height: 40),
                    ],
                  ),
                ),
              ),
            ),
    );
  }

  Widget _buildStatCard(String title, int count, IconData icon) {
    return Container(
      padding: EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        children: [
          Icon(icon, color: Color(0xFF2575FC), size: 30),
          SizedBox(height: 10),
          Text(
            count.toString(),
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: Color(0xFF2575FC),
            ),
          ),
          SizedBox(height: 5),
          Text(title, style: TextStyle(fontSize: 12, color: Colors.grey)),
        ],
      ),
    );
  }

  Widget _buildMenuItem(IconData icon, String title, VoidCallback onTap) {
    return ListTile(
      leading: Icon(icon, color: Color(0xFF2575FC)),
      title: Text(title, style: TextStyle(fontSize: 16)),
      trailing: Icon(Icons.arrow_forward_ios, size: 16, color: Colors.grey),
      onTap: onTap,
    );
  }

  void _showAboutDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Icon(Icons.flight_takeoff, color: Color(0xFF2575FC)),
            SizedBox(width: 10),
            Text("TravelEase"),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("Version 1.0.0"),
            SizedBox(height: 10),
            Text(
              "Your perfect travel companion. Discover amazing destinations, plan your trips, and share your experiences.",
              style: TextStyle(fontSize: 14, color: Colors.grey.shade700),
            ),
            SizedBox(height: 15),
            Text(
              "© 2025 TravelEase. All rights reserved.",
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text("Close"),
          ),
        ],
      ),
    );
  }
}
