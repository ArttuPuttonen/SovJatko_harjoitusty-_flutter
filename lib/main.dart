import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'dart:convert';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'User Management',
      theme: ThemeData(
        primarySwatch: Colors.blue,
      ),
      home: const HomePage(),
    );
  }
}

// User model
class User {
  final int id;
  final String name;
  final String email;
  final String phone;

  User({
    required this.id,
    required this.name,
    required this.email,
    required this.phone,
  });

  // Muunna User-olio Map-muotoon tietokantaa varten
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'email': email,
      'phone': phone,
    };
  }

  // Luo User-olio Map-datasta
  factory User.fromMap(Map<String, dynamic> map) {
    return User(
      id: map['id'],
      name: map['name'],
      email: map['email'],
      phone: map['phone'],
    );
  }
}

// Tietokantahallinta
class DatabaseHelper {
  static Database? _database;

  // Tietokannan getter
  static Future<Database> get database async {
    if (_database != null) {
      return _database!;
    }
    
    _database = await _initDatabase();
    return _database!;
  }

  // Alustetaan tietokanta
  static Future<Database> _initDatabase() async {
    String path = join(await getDatabasesPath(), 'users.db');
    
    return await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) {
        return db.execute(
          'CREATE TABLE users(id INTEGER PRIMARY KEY, name TEXT, email TEXT, phone TEXT)',
        );
      },
    );
  }

  // Lisää tai päivitä käyttäjä
  static Future<void> insertUser(User user) async {
    final db = await database;
    await db.insert(
      'users',
      user.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // Hae kaikki käyttäjät
  static Future<List<User>> getAllUsers() async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query('users');
    
    return List.generate(maps.length, (i) {
      return User.fromMap(maps[i]);
    });
  }

  // Poista käyttäjä ID:n perusteella
  static Future<void> deleteUser(int id) async {
    final db = await database;
    await db.delete(
      'users',
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  List<User> users = [];
  final TextEditingController userIdController = TextEditingController();
  String? errorMessage;

  @override
  void initState() {
    super.initState();
    loadUsers();
  }

  // Lataa käyttäjät tietokannasta
  Future<void> loadUsers() async {
    final loadedUsers = await DatabaseHelper.getAllUsers();
    setState(() {
      users = loadedUsers;
    });
  }

  // Hae yksittäinen käyttäjä API:sta
  Future<void> fetchUser() async {
    setState(() {
      errorMessage = null;
    });

    try {
      final response = await http.get(
        Uri.parse('http://jsonplaceholder.typicode.com/users/${userIdController.text}'),
        headers: {
          'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36',
          'Accept': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final user = User(
          id: data['id'],
          name: data['name'],
          email: data['email'],
          phone: data['phone'],
        );
        
        await DatabaseHelper.insertUser(user);
        userIdController.clear();
        loadUsers();
      } else {
        setState(() {
          errorMessage = 'Käyttäjää ei löytynyt';
        });
      }
    } catch (e) {
      setState(() {
        errorMessage = 'Virhe: $e';
      });
    }
  }

  // Hae kaikki käyttäjät API:sta
  Future<void> fetchAllUsers() async {
    setState(() {
      errorMessage = null;
    });

    try {
      final response = await http.get(
        Uri.parse('http://jsonplaceholder.typicode.com/users'),
        headers: {
          'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36',
          'Accept': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body);
        
        for (var userData in data) {
          final user = User(
            id: userData['id'],
            name: userData['name'],
            email: userData['email'],
            phone: userData['phone'],
          );
          await DatabaseHelper.insertUser(user);
        }
        
        loadUsers();
      } else {
        setState(() {
          errorMessage = 'Käyttäjien haku epäonnistui';
        });
      }
    } catch (e) {
      setState(() {
        errorMessage = 'Virhe: $e';
      });
    }
  }

  // Poista käyttäjä
  Future<void> deleteUser(int id) async {
    await DatabaseHelper.deleteUser(id);
    loadUsers();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Käyttäjät'),
      ),
      body: Column(
        children: [
          // Yksittäisen käyttäjän haku
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: userIdController,
                    decoration: const InputDecoration(
                      hintText: 'Syötä käyttäjän ID',
                      border: OutlineInputBorder(),
                    ),
                    keyboardType: TextInputType.number,
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: fetchUser,
                  child: const Text('Hae'),
                ),
              ],
            ),
          ),
          
          // Kaikkien käyttäjien haku
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8.0),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: fetchAllUsers,
                child: const Text('Hae kaikki käyttäjät'),
              ),
            ),
          ),
          
          // Virheilmoitus
          if (errorMessage != null)
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: Text(
                errorMessage!,
                style: const TextStyle(color: Colors.red),
              ),
            ),
          
          // Käyttäjälista
          Expanded(
            child: users.isEmpty
                ? const Center(child: Text('Ei käyttäjiä'))
                : ListView.builder(
                    itemCount: users.length,
                    itemBuilder: (context, index) {
                      final user = users[index];
                      return ListTile(
                        title: Text(user.name),
                        subtitle: Text(user.email),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete),
                          onPressed: () => deleteUser(user.id),
                        ),
                        onTap: () async {
                          await Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => UserDetailPage(user: user),
                            ),
                          );
                          // Päivitä lista kun palataan takaisin
                          loadUsers();
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    userIdController.dispose();
    super.dispose();
  }
}

class UserDetailPage extends StatelessWidget {
  final User user;

  const UserDetailPage({super.key, required this.user});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(user.name),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete),
            onPressed: () async {
              // Poista käyttäjä tietokannasta
              await DatabaseHelper.deleteUser(user.id);
              
              // Palaa takaisin edelliselle sivulle
              if (context.mounted) {
                Navigator.pop(context);
              }
            },
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 10),
            Text(
              'ID: ${user.id}',
              style: const TextStyle(fontSize: 18),
            ),
            const SizedBox(height: 10),
            Text(
              'Nimi: ${user.name}',
              style: const TextStyle(fontSize: 18),
            ),
            const SizedBox(height: 10),
            Text(
              'Sähköposti: ${user.email}',
              style: const TextStyle(fontSize: 18),
            ),
            const SizedBox(height: 10),
            Text(
              'Puhelin: ${user.phone}',
              style: const TextStyle(fontSize: 18),
            ),
          ],
        ),
      ),
    );
  }
}
