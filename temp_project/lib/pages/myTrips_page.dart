import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MyTripsPage extends StatefulWidget {
  const MyTripsPage({super.key});

  @override
  State<MyTripsPage> createState() => _MyTripsPageState();
}

class _MyTripsPageState extends State<MyTripsPage> {
  final _firestore = FirebaseFirestore.instance;
  bool isLoading = true;
  List<Map<String, dynamic>> trips = [];
  String? currentUserId;

  @override
  void initState() {
    super.initState();
    _loadTrips();
  }

  Future<void> _loadTrips() async {
    setState(() => isLoading = true);
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      currentUserId = prefs.getString('userId');

      if (currentUserId != null) {
        QuerySnapshot tripsSnapshot = await _firestore
            .collection('trips')
            .where('userId', isEqualTo: currentUserId)
            .get();

        List<Map<String, dynamic>> loadedTrips = [];
        for (var doc in tripsSnapshot.docs) {
          Map<String, dynamic> tripData = doc.data() as Map<String, dynamic>;
          tripData['id'] = doc.id;

          String status = _calculateStatus(
            tripData['startDate'] as Timestamp?,
            tripData['endDate'] as Timestamp?,
          );
          tripData['actualStatus'] = status;

          loadedTrips.add(tripData);
        }

        loadedTrips.sort((a, b) {
          Timestamp? aTime = a['createdAt'] as Timestamp?;
          Timestamp? bTime = b['createdAt'] as Timestamp?;
          if (aTime == null || bTime == null) return 0;
          return bTime.compareTo(aTime);
        });

        setState(() {
          trips = loadedTrips;
          isLoading = false;
        });
      } else {
        setState(() => isLoading = false);
      }
    } catch (e) {
      print("Error loading trips: $e");
      setState(() => isLoading = false);
    }
  }

  String _calculateStatus(Timestamp? startDate, Timestamp? endDate) {
    if (startDate == null || endDate == null) return 'Unknown';

    DateTime now = DateTime.now();
    DateTime start = startDate.toDate();
    DateTime end = endDate.toDate();

    if (now.isBefore(start)) {
      return 'Upcoming';
    } else if (now.isAfter(end)) {
      return 'Completed';
    } else {
      return 'Ongoing';
    }
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'Upcoming':
        return Colors.blue;
      case 'Ongoing':
        return Colors.green;
      case 'Completed':
        return Colors.grey;
      default:
        return Colors.grey;
    }
  }

  void _showAddTripDialog() {
    if (currentUserId == null) {
      Fluttertoast.showToast(msg: "Please login first");
      return;
    }

    final TextEditingController titleController = TextEditingController();
    final TextEditingController destinationController = TextEditingController();
    final TextEditingController notesController = TextEditingController();
    DateTime? startDate;
    DateTime? endDate;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text("Plan New Trip"),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: titleController,
                  decoration: InputDecoration(
                    labelText: "Trip Title",
                    hintText: "e.g., Summer Vacation",
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                SizedBox(height: 15),
                TextField(
                  controller: destinationController,
                  decoration: InputDecoration(
                    labelText: "Destination",
                    hintText: "e.g., Paris, France",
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
                    hintText: "Add any notes about your trip...",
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
                if (titleController.text.isEmpty ||
                    destinationController.text.isEmpty ||
                    startDate == null ||
                    endDate == null) {
                  Fluttertoast.showToast(
                    msg: "Please fill all required fields",
                  );
                  return;
                }

                // Close dialog
                Navigator.pop(context);

                // Show loading
                Fluttertoast.showToast(msg: "Creating trip...");

                // Create trip
                await _createTrip(
                  titleController.text,
                  destinationController.text,
                  startDate!,
                  endDate!,
                  notesController.text,
                );
              },
              child: Text("Create Trip"),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _createTrip(
    String title,
    String destination,
    DateTime startDate,
    DateTime endDate,
    String notes,
  ) async {
    try {
      if (currentUserId == null) {
        Fluttertoast.showToast(msg: "Please login first");
        return;
      }

      print("✈️ Creating trip in Firestore...");

      DocumentReference docRef = await _firestore.collection('trips').add({
        'userId': currentUserId,
        'title': title,
        'destination': destination,
        'startDate': Timestamp.fromDate(startDate),
        'endDate': Timestamp.fromDate(endDate),
        'notes': notes,
        'status': 'upcoming',
        'createdAt': FieldValue.serverTimestamp(),
      });

      print("✅ Trip created with ID: ${docRef.id}");

      Fluttertoast.showToast(msg: "✅ Trip created successfully!");

      // Reload trips
      await _loadTrips();
    } catch (e) {
      print("❌ Error creating trip: $e");
      Fluttertoast.showToast(msg: "❌ Error: ${e.toString()}");
    }
  }

  Future<void> _deleteTrip(String tripId) async {
    try {
      await _firestore.collection('trips').doc(tripId).delete();

      setState(() {
        trips.removeWhere((trip) => trip['id'] == tripId);
      });

      Fluttertoast.showToast(msg: "Trip deleted");
    } catch (e) {
      print("Error deleting trip: $e");
      Fluttertoast.showToast(msg: "Error deleting trip");
    }
  }

  String _formatDate(DateTime date) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return "${date.day} ${months[date.month - 1]}, ${date.year}";
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          "My Trips",
          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
        ),
        backgroundColor: Color(0xFF2575FC),
        elevation: 0,
        centerTitle: true,
      ),
      body: isLoading
          ? Center(child: CircularProgressIndicator())
          : trips.isEmpty
          ? _buildEmptyState()
          : Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.blue.shade50, Colors.white],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
              child: ListView.builder(
                padding: EdgeInsets.all(20),
                itemCount: trips.length,
                itemBuilder: (context, index) {
                  return _buildTripCard(trips[index]);
                },
              ),
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddTripDialog,
        backgroundColor: Color(0xFF2575FC),
        icon: Icon(Icons.add),
        label: Text("New Trip"),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.luggage, size: 100, color: Colors.grey.shade300),
          SizedBox(height: 20),
          Text(
            "No Trips Planned",
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: Colors.grey.shade600,
            ),
          ),
          SizedBox(height: 10),
          Text(
            "Start planning your next\nadventure today!",
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 16, color: Colors.grey.shade500),
          ),
          SizedBox(height: 30),
          ElevatedButton.icon(
            onPressed: _showAddTripDialog,
            icon: Icon(Icons.add),
            label: Text("Plan Your First Trip"),
            style: ElevatedButton.styleFrom(
              backgroundColor: Color(0xFF2575FC),
              foregroundColor: Colors.white,
              padding: EdgeInsets.symmetric(horizontal: 30, vertical: 15),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(25),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTripCard(Map<String, dynamic> trip) {
    String status = trip['actualStatus'] ?? 'Unknown';
    Color statusColor = _getStatusColor(status);
    DateTime? startDate = (trip['startDate'] as Timestamp?)?.toDate();
    DateTime? endDate = (trip['endDate'] as Timestamp?)?.toDate();

    return Container(
      margin: EdgeInsets.only(bottom: 15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 15,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [statusColor.withOpacity(0.7), statusColor],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(20),
                topRight: Radius.circular(20),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        trip['title'],
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(height: 5),
                      Row(
                        children: [
                          Icon(
                            Icons.location_on,
                            color: Colors.white70,
                            size: 16,
                          ),
                          SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              trip['destination'],
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 15,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Text(
                    status,
                    style: TextStyle(
                      color: statusColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (startDate != null && endDate != null)
                  Row(
                    children: [
                      Icon(
                        Icons.calendar_today,
                        color: Color(0xFF2575FC),
                        size: 20,
                      ),
                      SizedBox(width: 10),
                      Text(
                        "${startDate.day}/${startDate.month}/${startDate.year}",
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(width: 10),
                      Icon(Icons.arrow_forward, color: Colors.grey, size: 16),
                      SizedBox(width: 10),
                      Text(
                        "${endDate.day}/${endDate.month}/${endDate.year}",
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                if (trip['notes'] != null &&
                    trip['notes'].toString().isNotEmpty) ...[
                  SizedBox(height: 15),
                  Container(
                    padding: EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.note, color: Colors.grey, size: 18),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            trip['notes'],
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.grey.shade700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                SizedBox(height: 15),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton.icon(
                      onPressed: () {
                        showDialog(
                          context: context,
                          builder: (context) => AlertDialog(
                            title: Text("Delete Trip"),
                            content: Text(
                              "Are you sure you want to delete this trip?",
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(context),
                                child: Text("Cancel"),
                              ),
                              TextButton(
                                onPressed: () {
                                  _deleteTrip(trip['id']);
                                  Navigator.pop(context);
                                },
                                child: Text(
                                  "Delete",
                                  style: TextStyle(color: Colors.red),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                      icon: Icon(Icons.delete_outline, color: Colors.red),
                      label: Text(
                        "Delete",
                        style: TextStyle(color: Colors.red),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
