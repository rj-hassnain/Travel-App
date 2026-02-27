import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fluttertoast/fluttertoast.dart';

class ManageReviews extends StatefulWidget {
  const ManageReviews({super.key});

  @override
  State<ManageReviews> createState() => _ManageReviewsState();
}

class _ManageReviewsState extends State<ManageReviews> {
  final _firestore = FirebaseFirestore.instance;
  List<Map<String, dynamic>> reviews = [];
  bool isLoading = true;
  String searchQuery = "";
  String filterRating = "All";

  @override
  void initState() {
    super.initState();
    _loadReviews();
  }

  Future<void> _loadReviews() async {
    setState(() => isLoading = true);
    try {
      QuerySnapshot snapshot = await _firestore
          .collection('reviews')
          .orderBy('timestamp', descending: true)
          .get();

      List<Map<String, dynamic>> loadedReviews = [];
      for (var doc in snapshot.docs) {
        Map<String, dynamic> reviewData = doc.data() as Map<String, dynamic>;
        reviewData['id'] = doc.id;

        // Get user name
        try {
          DocumentSnapshot userDoc = await _firestore
              .collection('users')
              .doc(reviewData['userId'])
              .get();
          if (userDoc.exists) {
            Map<String, dynamic>? userData =
                userDoc.data() as Map<String, dynamic>?;
            reviewData['userName'] = userData?['name'] ?? 'Anonymous';
          } else {
            reviewData['userName'] = 'Deleted User';
          }
        } catch (e) {
          reviewData['userName'] = 'Anonymous';
        }

        loadedReviews.add(reviewData);
      }

      setState(() {
        reviews = loadedReviews;
        isLoading = false;
      });
    } catch (e) {
      print("Error loading reviews: $e");
      setState(() => isLoading = false);
    }
  }

  Future<void> _deleteReview(String reviewId) async {
    try {
      await _firestore.collection('reviews').doc(reviewId).delete();
      Fluttertoast.showToast(msg: "Review deleted");
      _loadReviews();
    } catch (e) {
      Fluttertoast.showToast(msg: "Error: ${e.toString()}");
    }
  }

  List<Map<String, dynamic>> get filteredReviews {
    List<Map<String, dynamic>> filtered = reviews;

    // Filter by search query
    if (searchQuery.isNotEmpty) {
      filtered = filtered.where((review) {
        String userName = (review['userName'] ?? '').toString().toLowerCase();
        String reviewText = (review['review'] ?? '').toString().toLowerCase();
        String destination = (review['destinationId'] ?? '')
            .toString()
            .toLowerCase();
        return userName.contains(searchQuery.toLowerCase()) ||
            reviewText.contains(searchQuery.toLowerCase()) ||
            destination.contains(searchQuery.toLowerCase());
      }).toList();
    }

    // Filter by rating
    if (filterRating != "All") {
      int rating = int.parse(filterRating);
      filtered = filtered.where((review) {
        double reviewRating = (review['rating'] ?? 0).toDouble();
        return reviewRating.round() == rating;
      }).toList();
    }

    return filtered;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text("Manage Reviews"),
        backgroundColor: Color(0xFF1A237E),
        actions: [
          IconButton(icon: Icon(Icons.refresh), onPressed: _loadReviews),
        ],
      ),
      body: Column(
        children: [
          // Search Bar
          Container(
            padding: EdgeInsets.all(15),
            color: Colors.white,
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    onChanged: (value) {
                      setState(() {
                        searchQuery = value;
                      });
                    },
                    decoration: InputDecoration(
                      hintText: "Search reviews...",
                      prefixIcon: Icon(Icons.search),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
                SizedBox(width: 10),
                DropdownButton<String>(
                  value: filterRating,
                  items: ['All', '5', '4', '3', '2', '1']
                      .map(
                        (rating) => DropdownMenuItem(
                          value: rating,
                          child: Row(
                            children: [
                              Icon(Icons.star, color: Colors.amber, size: 18),
                              Text(" $rating"),
                            ],
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (value) {
                    setState(() {
                      filterRating = value!;
                    });
                  },
                ),
              ],
            ),
          ),

          // Statistics
          Container(
            padding: EdgeInsets.symmetric(vertical: 10),
            color: Colors.orange.shade50,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                Text(
                  "Total: ${reviews.length}",
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                Text(
                  "Filtered: ${filteredReviews.length}",
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),

          // Reviews List
          Expanded(
            child: isLoading
                ? Center(child: CircularProgressIndicator())
                : filteredReviews.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.rate_review,
                          size: 80,
                          color: Colors.grey.shade300,
                        ),
                        SizedBox(height: 15),
                        Text(
                          "No reviews found",
                          style: TextStyle(fontSize: 16, color: Colors.grey),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: EdgeInsets.all(15),
                    itemCount: filteredReviews.length,
                    itemBuilder: (context, index) {
                      return _buildReviewCard(filteredReviews[index]);
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildReviewCard(Map<String, dynamic> review) {
    double rating = (review['rating'] ?? 0).toDouble();
    String reviewId = review['id'];
    Timestamp? timestamp = review['timestamp'] as Timestamp?;
    DateTime? date = timestamp?.toDate();

    return Container(
      margin: EdgeInsets.only(bottom: 15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: Color(0xFF1A237E),
                  child: Text(
                    (review['userName'] ?? 'A')[0].toUpperCase(),
                    style: TextStyle(color: Colors.white),
                  ),
                ),
                SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        review['userName'] ?? 'Anonymous',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      if (date != null)
                        Text(
                          "${date.day}/${date.month}/${date.year}",
                          style: TextStyle(color: Colors.grey, fontSize: 12),
                        ),
                    ],
                  ),
                ),
                Row(
                  children: List.generate(
                    5,
                    (index) => Icon(
                      index < rating ? Icons.star : Icons.star_border,
                      color: Colors.amber,
                      size: 18,
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: 10),

            // Destination Info
            Container(
              padding: EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: Colors.blue.shade50,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.location_on, size: 14, color: Colors.blue),
                  SizedBox(width: 5),
                  Text(
                    "Destination ID: ${review['destinationId'] ?? 'Unknown'}",
                    style: TextStyle(fontSize: 12, color: Colors.blue.shade900),
                  ),
                ],
              ),
            ),
            SizedBox(height: 10),

            // Review Text
            Container(
              padding: EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Text(
                review['review'] ?? '',
                style: TextStyle(fontSize: 14, height: 1.4),
              ),
            ),
            SizedBox(height: 10),

            // Actions
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton.icon(
                  onPressed: () {
                    showDialog(
                      context: context,
                      builder: (context) => AlertDialog(
                        title: Text("Delete Review"),
                        content: Text(
                          "Are you sure you want to delete this review? This action cannot be undone.",
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(context),
                            child: Text("Cancel"),
                          ),
                          ElevatedButton(
                            onPressed: () {
                              _deleteReview(reviewId);
                              Navigator.pop(context);
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.red,
                            ),
                            child: Text("Delete"),
                          ),
                        ],
                      ),
                    );
                  },
                  icon: Icon(Icons.delete, size: 18),
                  label: Text("Delete"),
                  style: TextButton.styleFrom(foregroundColor: Colors.red),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
