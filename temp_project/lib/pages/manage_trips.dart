import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fluttertoast/fluttertoast.dart';

class ManageTrips extends StatefulWidget {
  const ManageTrips({super.key});

  @override
  State<ManageTrips> createState() => _ManageTripsState();
}

class _ManageTripsState extends State<ManageTrips> {
  final _firestore = FirebaseFirestore.instance;
  List<Map<String, dynamic>> trips = [];
  bool isLoading = true;
  String searchQuery = "";
  String filterStatus = "All";

  int upcomingCount = 0;
  int ongoingCount = 0;
  int completedCount = 0;

  @override
  void initState() {
    super.initState();
    _loadTrips();
  }

  Future<void> _loadTrips() async {
    setState(() => isLoading = true);
    try {
      QuerySnapshot snapshot = await _firestore
          .collection('trips')
          .orderBy('createdAt', descending: true)
          .get();

      List<Map<String, dynamic>> loadedTrips = [];
      int upcoming = 0, ongoing = 0, completed = 0;

      for (var doc in snapshot.docs) {
        Map<String, dynamic> tripData = doc.data() as Map<String, dynamic>;
        tripData['id'] = doc.id;

        // Get user name
        try {
          DocumentSnapshot userDoc = await _firestore
              .collection('users')
              .doc(tripData['userId'])
              .get();
          if (userDoc.exists) {
            Map<String, dynamic>? userData =
                userDoc.data() as Map<String, dynamic>?;
            tripData['userName'] = userData?['name'] ?? 'Anonymous';
          } else {
            tripData['userName'] = 'Deleted User';
          }
        } catch (e) {
          tripData['userName'] = 'Anonymous';
        }

        // Calculate actual status based on dates
        String status = _calculateStatus(
          tripData['startDate'] as Timestamp?,
          tripData['endDate'] as Timestamp?,
        );
        tripData['actualStatus'] = status;

        if (status == 'Upcoming') upcoming++;
        if (status == 'Ongoing') ongoing++;
        if (status == 'Completed') completed++;

        loadedTrips.add(tripData);
      }

      setState(() {
        trips = loadedTrips;
        upcomingCount = upcoming;
        ongoingCount = ongoing;
        completedCount = completed;
        isLoading = false;
      });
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

  Future<void> _deleteTrip(String tripId) async {
    try {
      await _firestore.collection('trips').doc(tripId).delete();
      Fluttertoast.showToast(msg: "Trip deleted");
      _loadTrips();
    } catch (e) {
      Fluttertoast.showToast(msg: "Error: ${e.toString()}");
    }
  }

  List<Map<String, dynamic>> get filteredTrips {
    List<Map<String, dynamic>> filtered = trips;

    // Filter by search query
    if (searchQuery.isNotEmpty) {
      filtered = filtered.where((trip) {
        String userName = (trip['userName'] ?? '').toString().toLowerCase();
        String destination = (trip['destination'] ?? '')
            .toString()
            .toLowerCase();
        String title = (trip['title'] ?? '').toString().toLowerCase();
        return userName.contains(searchQuery.toLowerCase()) ||
            destination.contains(searchQuery.toLowerCase()) ||
            title.contains(searchQuery.toLowerCase());
      }).toList();
    }

    // Filter by status
    if (filterStatus != "All") {
      filtered = filtered.where((trip) {
        return trip['actualStatus'] == filterStatus;
      }).toList();
    }

    return filtered;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text("Manage Trips"),
        backgroundColor: Color(0xFF1A237E),
        actions: [IconButton(icon: Icon(Icons.refresh), onPressed: _loadTrips)],
      ),
      body: Column(
        children: [
          // Search Bar & Filter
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
                      hintText: "Search trips...",
                      prefixIcon: Icon(Icons.search),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
                SizedBox(width: 10),
                DropdownButton<String>(
                  value: filterStatus,
                  items: ['All', 'Upcoming', 'Ongoing', 'Completed']
                      .map(
                        (status) => DropdownMenuItem(
                          value: status,
                          child: Text(status),
                        ),
                      )
                      .toList(),
                  onChanged: (value) {
                    setState(() {
                      filterStatus = value!;
                    });
                  },
                ),
              ],
            ),
          ),

          // Statistics
          Container(
            padding: EdgeInsets.symmetric(vertical: 12),
            color: Colors.green.shade50,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildStatusChip("Upcoming", upcomingCount, Colors.blue),
                _buildStatusChip("Ongoing", ongoingCount, Colors.green),
                _buildStatusChip("Completed", completedCount, Colors.grey),
              ],
            ),
          ),

          // Trips List
          Expanded(
            child: isLoading
                ? Center(child: CircularProgressIndicator())
                : filteredTrips.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.flight_takeoff,
                          size: 80,
                          color: Colors.grey.shade300,
                        ),
                        SizedBox(height: 15),
                        Text(
                          "No trips found",
                          style: TextStyle(fontSize: 16, color: Colors.grey),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: EdgeInsets.all(15),
                    itemCount: filteredTrips.length,
                    itemBuilder: (context, index) {
                      return _buildTripCard(filteredTrips[index]);
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusChip(String label, int count, Color color) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color),
      ),
      child: Text(
        "$label: $count",
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.bold,
          fontSize: 12,
        ),
      ),
    );
  }

  Widget _buildTripCard(Map<String, dynamic> trip) {
    String status = trip['actualStatus'] ?? 'Unknown';
    Color statusColor = _getStatusColor(status);
    String tripId = trip['id'];
    DateTime? startDate = (trip['startDate'] as Timestamp?)?.toDate();
    DateTime? endDate = (trip['endDate'] as Timestamp?)?.toDate();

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
      child: Column(
        children: [
          // Header with status
          Container(
            padding: EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: statusColor.withOpacity(0.1),
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(15),
                topRight: Radius.circular(15),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        trip['title'] ?? 'No Title',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(height: 5),
                      Row(
                        children: [
                          Icon(Icons.location_on, size: 14, color: Colors.grey),
                          SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              trip['destination'] ?? 'Unknown',
                              style: TextStyle(
                                color: Colors.grey,
                                fontSize: 14,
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
                    color: statusColor,
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Text(
                    status,
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Details
          Padding(
            padding: EdgeInsets.all(15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // User Info
                Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: Color(0xFF1A237E),
                      radius: 16,
                      child: Text(
                        (trip['userName'] ?? 'U')[0].toUpperCase(),
                        style: TextStyle(color: Colors.white, fontSize: 14),
                      ),
                    ),
                    SizedBox(width: 10),
                    Text(
                      "Booked by: ${trip['userName'] ?? 'Unknown'}",
                      style: TextStyle(fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
                SizedBox(height: 15),

                // Dates
                if (startDate != null && endDate != null) ...[
                  Row(
                    children: [
                      Icon(Icons.calendar_today, size: 18, color: Colors.blue),
                      SizedBox(width: 10),
                      Text(
                        "${startDate.day}/${startDate.month}/${startDate.year}",
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      SizedBox(width: 10),
                      Icon(Icons.arrow_forward, size: 16, color: Colors.grey),
                      SizedBox(width: 10),
                      Text(
                        "${endDate.day}/${endDate.month}/${endDate.year}",
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  SizedBox(height: 10),
                ],

                // Notes
                if (trip['notes'] != null &&
                    trip['notes'].toString().isNotEmpty)
                  Container(
                    padding: EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.note, size: 16, color: Colors.grey),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            trip['notes'],
                            style: TextStyle(fontSize: 13),
                          ),
                        ),
                      ],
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
                            title: Text("Delete Trip"),
                            content: Text(
                              "Are you sure you want to delete this trip?",
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(context),
                                child: Text("Cancel"),
                              ),
                              ElevatedButton(
                                onPressed: () {
                                  _deleteTrip(tripId);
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
        ],
      ),
    );
  }
}
