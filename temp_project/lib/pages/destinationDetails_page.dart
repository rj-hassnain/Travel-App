  import 'package:flutter/material.dart';
  import 'package:cloud_firestore/cloud_firestore.dart';
  import 'package:fluttertoast/fluttertoast.dart';
  import 'package:shared_preferences/shared_preferences.dart';

  class DestinationDetailsPage extends StatefulWidget {
    final String destinationId;
    final String name;
    final String country;
    final String imageUrl;
    final double rating;
    final String price;

    const DestinationDetailsPage({super.key, 
      required this.destinationId,
      required this.name,
      required this.country,
      required this.imageUrl,
      required this.rating,
      required this.price,
    });

    @override
    State<DestinationDetailsPage> createState() => _DestinationDetailsPageState();
  }

  class _DestinationDetailsPageState extends State<DestinationDetailsPage> {
    final _firestore = FirebaseFirestore.instance;
    bool isFavorite = false;
    bool isLoading = true;
    List<Map<String, dynamic>> reviews = [];
    int selectedTab = 0;
    String? currentUserId;

    @override
    void initState() {
      super.initState();
      _initializeUser();
    }

    Future<void> _initializeUser() async {
      try {
        SharedPreferences prefs = await SharedPreferences.getInstance();
        currentUserId = prefs.getString('userId');

        if (currentUserId != null) {
          await _checkIfFavorite();
          await _loadReviews();
        } else {
          setState(() => isLoading = false);
          print("⚠️ No user logged in");
        }
      } catch (e) {
        print("Error initializing user: $e");
        setState(() => isLoading = false);
      }
    }

    Future<void> _checkIfFavorite() async {
      if (currentUserId == null) return;

      try {
        DocumentSnapshot userDoc = await _firestore
            .collection('users')
            .doc(currentUserId)
            .get();

        if (userDoc.exists) {
          List favorites = userDoc['favoriteDestinations'] ?? [];
          setState(() {
            isFavorite = favorites.contains(widget.destinationId);
            isLoading = false;
          });
        }
      } catch (e) {
        print("Error checking favorite: $e");
        setState(() => isLoading = false);
      }
    }

    Future<void> _loadReviews() async {
      try {
        QuerySnapshot reviewsSnapshot = await _firestore
            .collection('reviews')
            .where('destinationId', isEqualTo: widget.destinationId)
            .orderBy('timestamp', descending: true)
            .limit(10)
            .get();

        List<Map<String, dynamic>> loadedReviews = [];
        for (var doc in reviewsSnapshot.docs) {
          Map<String, dynamic> reviewData = doc.data() as Map<String, dynamic>;

          DocumentSnapshot userDoc = await _firestore
              .collection('users')
              .doc(reviewData['userId'])
              .get();
          reviewData['userName'] = userDoc.exists ? userDoc['name'] : 'Anonymous';

          loadedReviews.add(reviewData);
        }

        setState(() {
          reviews = loadedReviews;
        });
      } catch (e) {
        print("Error loading reviews: $e");
      }
    }

    Future<void> _toggleFavorite() async {
      if (currentUserId == null) {
        Fluttertoast.showToast(msg: "Please login first");
        return;
      }

      try {
        DocumentReference userRef = _firestore
            .collection('users')
            .doc(currentUserId);

        if (isFavorite) {
          // Remove from favorites collection
          QuerySnapshot favDocs = await _firestore
              .collection('favorites')
              .where('userId', isEqualTo: currentUserId)
              .where('destinationId', isEqualTo: widget.destinationId)
              .get();

          for (var doc in favDocs.docs) {
            await doc.reference.delete();
          }

          // Remove from user's array
          await userRef.update({
            'favoriteDestinations': FieldValue.arrayRemove([
              widget.destinationId,
            ]),
          });

          Fluttertoast.showToast(msg: "Removed from favorites");
        } else {
          // Add to favorites collection
          await _firestore.collection('favorites').add({
            'userId': currentUserId,
            'destinationId': widget.destinationId,
            'name': widget.name,
            'country': widget.country,
            'image': widget.imageUrl,
            'rating': widget.rating,
            'price': widget.price,
            'addedAt': FieldValue.serverTimestamp(),
          });

          // Add to user's array
          await userRef.update({
            'favoriteDestinations': FieldValue.arrayUnion([widget.destinationId]),
          });

          Fluttertoast.showToast(msg: "Added to favorites ❤️");
        }

        setState(() {
          isFavorite = !isFavorite;
        });
      } catch (e) {
        print("Error toggling favorite: $e");
        Fluttertoast.showToast(msg: "Error: ${e.toString()}");
      }
    }

    void _showReviewDialog() {
      if (currentUserId == null) {
        Fluttertoast.showToast(msg: "Please login first");
        return;
      }

      final TextEditingController reviewController = TextEditingController();
      double userRating = 5.0;

      showDialog(
        context: context,
        builder: (context) => StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: Text("Write a Review"),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text("Rating:"),
                Slider(
                  value: userRating,
                  min: 1,
                  max: 5,
                  divisions: 4,
                  label: userRating.toString(),
                  onChanged: (value) {
                    setDialogState(() {
                      userRating = value;
                    });
                  },
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(
                    5,
                    (index) => Icon(
                      index < userRating ? Icons.star : Icons.star_border,
                      color: Colors.amber,
                      size: 30,
                    ),
                  ),
                ),
                SizedBox(height: 15),
                TextField(
                  controller: reviewController,
                  maxLines: 4,
                  decoration: InputDecoration(
                    hintText: "Share your experience...",
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text("Cancel"),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Color(0xFF2575FC),
                  foregroundColor: Colors.white,
                ),
                onPressed: () async {
                  String reviewText = reviewController.text.trim();

                  if (reviewText.isEmpty) {
                    Fluttertoast.showToast(msg: "Please write a review");
                    return;
                  }

                  // Close dialog first
                  Navigator.pop(context);

                  // Show loading
                  Fluttertoast.showToast(msg: "Submitting review...");

                  // Submit review
                  try {
                    await _firestore.collection('reviews').add({
                      'destinationId': widget.destinationId,
                      'userId': currentUserId,
                      'rating': userRating,
                      'review': reviewText,
                      'timestamp': FieldValue.serverTimestamp(),
                    });

                    Fluttertoast.showToast(msg: "Review submitted! 🎉");
                    await _loadReviews();
                  } catch (e) {
                    print("Error submitting review: $e");
                    Fluttertoast.showToast(msg: "Error submitting review");
                  }
                },
                child: Text("Submit Review"),
              ),
            ],
          ),
        ),
      );
    }

    void _showBookingDialog() {
      if (currentUserId == null) {
        Fluttertoast.showToast(msg: "Please login first");
        return;
      }

      final TextEditingController titleController = TextEditingController(
        text: "Trip to ${widget.name}",
      );
      DateTime? startDate;
      DateTime? endDate;
      final TextEditingController notesController = TextEditingController();

      showDialog(
        context: context,
        builder: (context) => StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: Text("Book Your Trip"),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: titleController,
                    decoration: InputDecoration(
                      labelText: "Trip Title",
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  SizedBox(height: 15),
                  Text(
                    "Start Date:",
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  SizedBox(height: 5),
                  InkWell(
                    onTap: () async {
                      DateTime? picked = await showDatePicker(
                        context: context,
                        initialDate: DateTime.now(),
                        firstDate: DateTime.now(),
                        lastDate: DateTime(2030),
                      );
                      if (picked != null) {
                        setDialogState(() {
                          startDate = picked;
                        });
                      }
                    },
                    child: Container(
                      padding: EdgeInsets.all(15),
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.calendar_today, color: Colors.grey),
                          SizedBox(width: 10),
                          Text(
                            startDate != null
                                ? "${startDate!.day}/${startDate!.month}/${startDate!.year}"
                                : "Select start date",
                            style: TextStyle(
                              color: startDate != null
                                  ? Colors.black
                                  : Colors.grey,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SizedBox(height: 15),
                  Text(
                    "End Date:",
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  SizedBox(height: 5),
                  InkWell(
                    onTap: () async {
                      DateTime? picked = await showDatePicker(
                        context: context,
                        initialDate: startDate ?? DateTime.now(),
                        firstDate: startDate ?? DateTime.now(),
                        lastDate: DateTime(2030),
                      );
                      if (picked != null) {
                        setDialogState(() {
                          endDate = picked;
                        });
                      }
                    },
                    child: Container(
                      padding: EdgeInsets.all(15),
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.calendar_today, color: Colors.grey),
                          SizedBox(width: 10),
                          Text(
                            endDate != null
                                ? "${endDate!.day}/${endDate!.month}/${endDate!.year}"
                                : "Select end date",
                            style: TextStyle(
                              color: endDate != null ? Colors.black : Colors.grey,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SizedBox(height: 15),
                  TextField(
                    controller: notesController,
                    maxLines: 3,
                    decoration: InputDecoration(
                      labelText: "Notes (Optional)",
                      hintText: "Add any notes...",
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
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
                style: ElevatedButton.styleFrom(
                  backgroundColor: Color(0xFF2575FC),
                  foregroundColor: Colors.white,
                ),
                onPressed: () async {
                  if (startDate == null || endDate == null) {
                    Fluttertoast.showToast(msg: "Please select dates");
                    return;
                  }

                  // Close dialog
                  Navigator.pop(context);

                  // Show loading
                  Fluttertoast.showToast(msg: "Booking trip...");

                  try {
                    await _firestore.collection('trips').add({
                      'userId': currentUserId,
                      'title': titleController.text,
                      'destination': "${widget.name}, ${widget.country}",
                      'startDate': Timestamp.fromDate(startDate!),
                      'endDate': Timestamp.fromDate(endDate!),
                      'notes': notesController.text,
                      'status': 'upcoming',
                      'createdAt': FieldValue.serverTimestamp(),
                    });

                    Fluttertoast.showToast(msg: "Trip booked successfully! ✈️");
                  } catch (e) {
                    print("Error booking trip: $e");
                    Fluttertoast.showToast(msg: "Error: ${e.toString()}");
                  }
                },
                child: Text("Book Trip"),
              ),
            ],
          ),
        ),
      );
    }

    @override
    Widget build(BuildContext context) {
      return Scaffold(
        body: CustomScrollView(
          slivers: [
            SliverAppBar(
              expandedHeight: 350,
              pinned: true,
              backgroundColor: Color(0xFF2575FC),
              leading: IconButton(
                icon: CircleAvatar(
                  backgroundColor: Colors.white,
                  child: Icon(Icons.arrow_back, color: Color(0xFF2575FC)),
                ),
                onPressed: () => Navigator.pop(context),
              ),
              actions: [
                isLoading
                    ? Padding(
                        padding: EdgeInsets.all(12),
                        child: SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              Colors.white,
                            ),
                          ),
                        ),
                      )
                    : IconButton(
                        icon: CircleAvatar(
                          backgroundColor: Colors.white,
                          child: Icon(
                            isFavorite ? Icons.favorite : Icons.favorite_border,
                            color: isFavorite ? Colors.red : Color(0xFF2575FC),
                          ),
                        ),
                        onPressed: _toggleFavorite,
                      ),
                SizedBox(width: 10),
              ],
              flexibleSpace: FlexibleSpaceBar(
                background: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.network(
                      widget.imageUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stack) => Container(
                        color: Colors.grey.shade300,
                        child: Icon(Icons.image, size: 100, color: Colors.grey),
                      ),
                    ),
                    Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Colors.transparent,
                            Colors.black.withOpacity(0.7),
                          ],
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Container(
                color: Colors.white,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      widget.name,
                                      style: TextStyle(
                                        fontSize: 28,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    SizedBox(height: 5),
                                    Row(
                                      children: [
                                        Icon(
                                          Icons.location_on,
                                          size: 18,
                                          color: Colors.grey,
                                        ),
                                        SizedBox(width: 5),
                                        Text(
                                          widget.country,
                                          style: TextStyle(
                                            fontSize: 16,
                                            color: Colors.grey,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.amber.withOpacity(0.2),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.star,
                                      color: Colors.amber,
                                      size: 20,
                                    ),
                                    SizedBox(width: 5),
                                    Text(
                                      widget.rating.toString(),
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: EdgeInsets.symmetric(horizontal: 20),
                      child: Row(
                        children: [
                          _buildTab("Overview", 0),
                          SizedBox(width: 10),
                          _buildTab("Reviews", 1),
                        ],
                      ),
                    ),
                    Divider(),
                    selectedTab == 0 ? _buildOverviewTab() : _buildReviewsTab(),
                    SizedBox(height: 100),
                  ],
                ),
              ),
            ),
          ],
        ),
        bottomSheet: _buildBottomSheet(),
      );
    }

    Widget _buildTab(String title, int index) {
      bool isSelected = selectedTab == index;
      return GestureDetector(
        onTap: () {
          setState(() {
            selectedTab = index;
          });
        },
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          decoration: BoxDecoration(
            color: isSelected ? Color(0xFF2575FC) : Colors.transparent,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            title,
            style: TextStyle(
              color: isSelected ? Colors.white : Colors.grey,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ),
      );
    }

    Widget _buildOverviewTab() {
      return Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "About",
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 10),
            Text(
              "Discover the beauty and wonder of ${widget.name}. This stunning destination offers breathtaking views, rich culture, and unforgettable experiences.",
              style: TextStyle(
                fontSize: 15,
                color: Colors.grey.shade700,
                height: 1.5,
              ),
            ),
            SizedBox(height: 25),
            Text(
              "Highlights",
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 15),
            _buildHighlight(Icons.wb_sunny, "Best Time", "March - October"),
            _buildHighlight(Icons.attach_money, "Budget", widget.price),
            _buildHighlight(Icons.language, "Language", "English, Local"),
            _buildHighlight(Icons.flight, "Travel Time", "10-12 hours"),
          ],
        ),
      );
    }

    Widget _buildHighlight(IconData icon, String title, String value) {
      return Container(
        margin: EdgeInsets.only(bottom: 12),
        padding: EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: Colors.blue.shade50,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Container(
              padding: EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Color(0xFF2575FC).withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: Color(0xFF2575FC)),
            ),
            SizedBox(width: 15),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: TextStyle(color: Colors.grey, fontSize: 13)),
                  Text(
                    value,
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    Widget _buildReviewsTab() {
      return Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  "User Reviews",
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                ElevatedButton.icon(
                  onPressed: _showReviewDialog,
                  icon: Icon(Icons.rate_review, size: 18),
                  label: Text("Write Review"),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Color(0xFF2575FC),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: 20),
            reviews.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(40),
                      child: Column(
                        children: [
                          Icon(
                            Icons.reviews_outlined,
                            size: 60,
                            color: Colors.grey,
                          ),
                          SizedBox(height: 15),
                          Text(
                            "No reviews yet",
                            style: TextStyle(fontSize: 16, color: Colors.grey),
                          ),
                          SizedBox(height: 5),
                          Text(
                            "Be the first to review!",
                            style: TextStyle(fontSize: 14, color: Colors.grey),
                          ),
                        ],
                      ),
                    ),
                  )
                : Column(
                    children: reviews.map((review) {
                      return Container(
                        margin: EdgeInsets.only(bottom: 15),
                        padding: EdgeInsets.all(15),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade50,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.grey.shade200),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    CircleAvatar(
                                      backgroundColor: Color(0xFF2575FC),
                                      child: Text(
                                        review['userName'][0].toUpperCase(),
                                        style: TextStyle(color: Colors.white),
                                      ),
                                    ),
                                    SizedBox(width: 10),
                                    Text(
                                      review['userName'],
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                      ),
                                    ),
                                  ],
                                ),
                                Row(
                                  children: List.generate(
                                    5,
                                    (index) => Icon(
                                      index < review['rating']
                                          ? Icons.star
                                          : Icons.star_border,
                                      color: Colors.amber,
                                      size: 18,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            SizedBox(height: 10),
                            Text(
                              review['review'],
                              style: TextStyle(
                                fontSize: 14,
                                color: Colors.grey.shade700,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
          ],
        ),
      );
    }

    Widget _buildBottomSheet() {
      return Container(
        padding: EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 10,
              offset: Offset(0, -5),
            ),
          ],
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "Total Price",
                        style: TextStyle(
                          color: Colors.grey.shade600,
                          fontSize: 13,
                        ),
                      ),
                      SizedBox(height: 3),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            widget.price,
                            style: TextStyle(
                              fontSize: 32,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF2575FC),
                            ),
                          ),
                          SizedBox(width: 5),
                          Padding(
                            padding: EdgeInsets.only(bottom: 5),
                            child: Text(
                              "per person",
                              style: TextStyle(color: Colors.grey, fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.amber.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: Colors.amber),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.star, color: Colors.amber, size: 16),
                        SizedBox(width: 5),
                        Text(
                          widget.rating.toString(),
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              SizedBox(height: 15),
              ElevatedButton(
                onPressed: _showBookingDialog,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Color(0xFF2575FC),
                  foregroundColor: Colors.white,
                  padding: EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                  ),
                  elevation: 3,
                  minimumSize: Size(double.infinity, 0),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.flight_takeoff, size: 22),
                    SizedBox(width: 10),
                    Text(
                      "Book This Trip",
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }
  }
