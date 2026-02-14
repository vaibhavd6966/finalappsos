import 'dart:async';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:audioplayers/audioplayers.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final TextEditingController numberController = TextEditingController();
  List<String> contacts = [];
  final AudioPlayer player = AudioPlayer();
  StreamSubscription<Position>? positionStream;

  @override
  void initState() {
    super.initState();
    loadContacts();
  }

  // SAVE CONTACTS
  Future<void> saveContacts() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('contacts', contacts);
  }

  Future<void> loadContacts() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      contacts = prefs.getStringList('contacts') ?? [];
    });
  }

  void addContact() {
    String number = numberController.text.trim();

    if (number.length != 10 || !RegExp(r'^[0-9]+$').hasMatch(number)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Enter valid 10 digit number")),
      );
      return;
    }

    setState(() {
      contacts.add(number);
      numberController.clear();
    });

    saveContacts();
  }

  void deleteContact(int index) {
    setState(() {
      contacts.removeAt(index);
    });
    saveContacts();
  }

  // 🔊 SIREN
  Future<void> playSiren() async {
    await player.setReleaseMode(ReleaseMode.loop);
    await player.play(AssetSource('siren.mp3'));
  }

  Future<void> stopSiren() async {
    await player.stop();
  }

  // 📍 CONTINUOUS LIVE TRACKING
  Future<void> startLiveTracking() async {
    LocationPermission permission = await Geolocator.requestPermission();

    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      return;
    }

    positionStream =
        Geolocator.getPositionStream(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            distanceFilter: 10,
          ),
        ).listen((Position position) async {
          String link =
              "https://www.google.com/maps?q=${position.latitude},${position.longitude}";

          String message = "🚨 LIVE LOCATION:\n$link";

          for (String number in contacts) {
            final Uri smsUri = Uri(
              scheme: 'sms',
              path: number,
              queryParameters: {'body': message},
            );

            await launchUrl(smsUri, mode: LaunchMode.externalApplication);
          }
        });
  }

  void stopLiveTracking() {
    positionStream?.cancel();
  }

  Future<void> sendSOS() async {
    await playSiren();
    await startLiveTracking();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("SOS App"), backgroundColor: Colors.red),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: numberController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      hintText: "Enter 10 digit number",
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                ElevatedButton(onPressed: addContact, child: const Text("Add")),
              ],
            ),
            const SizedBox(height: 20),
            Expanded(
              child: ListView.builder(
                itemCount: contacts.length,
                itemBuilder: (context, index) {
                  return Card(
                    child: ListTile(
                      title: Text(contacts[index]),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete, color: Colors.red),
                        onPressed: () => deleteContact(index),
                      ),
                    ),
                  );
                },
              ),
            ),
            ElevatedButton(
              onPressed: sendSOS,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                padding: const EdgeInsets.symmetric(
                  horizontal: 50,
                  vertical: 20,
                ),
              ),
              child: const Text("SOS", style: TextStyle(fontSize: 22)),
            ),
            const SizedBox(height: 10),
            ElevatedButton(
              onPressed: () {
                stopSiren();
                stopLiveTracking();
              },
              child: const Text("STOP"),
            ),
          ],
        ),
      ),
    );
  }
}
