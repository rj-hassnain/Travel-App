import 'package:cloud_firestore/cloud_firestore.dart';

class FavoriteData {
  static final FirebaseFirestore _db = FirebaseFirestore.instance;
  static const String collection = 'favorites';

 
  static Future<void> addFavorite(String userId, String destinationId) async {
    try {
      await _db.collection(collection).doc('${userId}_$destinationId').set({
        'userId': userId,
        'destinationId': destinationId,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      print('Error adding favorite: $e');
    }
  }

 
  static Future<void> removeFavorite(String userId, String destinationId) async {
    try {
      await _db.collection(collection).doc('${userId}_$destinationId').delete();
    } catch (e) {
      print('Error removing favorite: $e');
    }
  }

 
  static Future<List<String>> getUserFavorites(String userId) async {
    try {
      final snapshot = await _db
          .collection(collection)
          .where('userId', isEqualTo: userId)
          .get();
      return snapshot.docs.map((doc) => doc['destinationId'] as String).toList();
    } catch (e) {
      print('Error getting favorites: $e');
      return [];
    }
  }

  
  static Future<bool> isFavorite(String userId, String destinationId) async {
    try {
      final doc = await _db
          .collection(collection)
          .doc('${userId}_$destinationId')
          .get();
      return doc.exists;
    } catch (e) {
      print('Error checking favorite: $e');
      return false;
    }
  }
}