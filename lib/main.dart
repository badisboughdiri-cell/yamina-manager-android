import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

const cloudName = 'ti3vmpak';
const uploadPreset = 'yamina_upload';

const cream = Color(0xFFFAF6F0);
const brown = Color(0xFF96745B);
const dark = Color(0xFF44372F);

final auth = FirebaseAuth.instance;
final db = FirebaseFirestore.instance;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  runApp(const YaminaManagerApp());
}

class YaminaManagerApp extends StatelessWidget {
  const YaminaManagerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'YAMINA MANAGER',
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: cream,
        colorScheme: ColorScheme.fromSeed(
          seedColor: brown,
          primary: brown,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: cream,
          foregroundColor: dark,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      home: const AuthGate(),
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  Future<bool> isManager(User user) async {
    final doc = await db.collection('managers').doc(user.uid).get();
    return doc.exists && doc.data()?['active'] == true;
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: auth.authStateChanges(),
      builder: (context, authSnapshot) {
        if (authSnapshot.connectionState == ConnectionState.waiting) {
          return const LoadingPage();
        }

        final user = authSnapshot.data;
        if (user == null) return const LoginPage();

        return FutureBuilder<bool>(
          future: isManager(user),
          builder: (context, managerSnapshot) {
            if (managerSnapshot.connectionState == ConnectionState.waiting) {
              return const LoadingPage();
            }

            if (managerSnapshot.hasError) {
              return ErrorPage(
                message: 'Impossible de vérifier les autorisations.',
                onRetry: () => auth.signOut(),
              );
            }

            if (managerSnapshot.data != true) {
              return ErrorPage(
                message: 'Ce compte n’est pas autorisé à gérer la boutique.',
                onRetry: () => auth.signOut(),
              );
            }

            return const DashboardPage();
          },
        );
      },
    );
  }
}

class LoadingPage extends StatelessWidget {
  const LoadingPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: CircularProgressIndicator(color: brown),
      ),
    );
  }
}

class ErrorPage extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const ErrorPage({
    super.key,
    required this.message,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.lock_outline, size: 48, color: brown),
              const SizedBox(height: 16),
              Text(message, textAlign: TextAlign.center),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: onRetry,
                child: const Text('Se déconnecter'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  bool loading = false;
  bool hidePassword = true;
  String? error;

  Future<void> login() async {
    final email = emailController.text.trim();
    final password = passwordController.text;

    if (email.isEmpty || password.isEmpty) {
      setState(() => error = 'Veuillez saisir votre email et mot de passe.');
      return;
    }

    setState(() {
      loading = true;
      error = null;
    });

    try {
      final result = await auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      final manager = await db
          .collection('managers')
          .doc(result.user!.uid)
          .get();

      if (!manager.exists || manager.data()?['active'] != true) {
        await auth.signOut();
        throw Exception('Compte non autorisé.');
      }
    } on FirebaseAuthException catch (e) {
      if (e.code == 'user-not-found' ||
          e.code == 'wrong-password' ||
          e.code == 'invalid-credential') {
        error = 'Email ou mot de passe incorrect.';
      } else if (e.code == 'invalid-email') {
        error = 'Adresse email invalide.';
      } else {
        error = e.message ?? 'Erreur de connexion.';
      }
    } catch (e) {
      error = e.toString().replaceFirst('Exception: ', '');
    }

    if (mounted) {
      setState(() => loading = false);
    }
  }

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                const CircleAvatar(
                  radius: 42,
                  backgroundColor: Color(0xFFEADCCD),
                  child: Icon(Icons.cake_outlined, size: 42, color: brown),
                ),
                const SizedBox(height: 20),
                const Text(
                  'YAMINA MANAGER',
                  style: TextStyle(
                    fontSize: 25,
                    fontWeight: FontWeight.bold,
                    color: dark,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Gâteaux Yamina',
                  style: TextStyle(color: Colors.black54),
                ),
                const SizedBox(height: 36),
                TextField(
                  controller: emailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Adresse email',
                    prefixIcon: Icon(Icons.email_outlined),
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: passwordController,
                  obscureText: hidePassword,
                  decoration: InputDecoration(
                    labelText: 'Mot de passe',
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      onPressed: () {
                        setState(() => hidePassword = !hidePassword);
                      },
                      icon: Icon(
                        hidePassword
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                    ),
                  ),
                  onSubmitted: (_) => login(),
                ),
                if (error != null) ...[
                  const SizedBox(height: 14),
                  Text(
                    error!,
                    style: const TextStyle(color: Colors.red),
                    textAlign: TextAlign.center,
                  ),
                ],
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: FilledButton(
                    onPressed: loading ? null : login,
                    child: loading
                        ? const SizedBox(
                            height: 22,
                            width: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text('Se connecter'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class Product {
  final String id;
  final String name;
  final String category;
  final String description;
  final double price;
  final bool available;
  final String imageUrl;

  const Product({
    required this.id,
    required this.name,
    required this.category,
    required this.description,
    required this.price,
    required this.available,
    required this.imageUrl,
  });

  factory Product.fromDocument(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data();

    return Product(
      id: doc.id,
      name: (data['name'] ?? '').toString(),
      category: (data['category'] ?? 'Autres').toString(),
      description: (data['description'] ?? '').toString(),
      price: (data['price'] as num?)?.toDouble() ?? 0,
      available: data['available'] == true,
      imageUrl: (data['imageUrl'] ?? '').toString(),
    );
  }
}

class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key});

  Future<void> toggleProduct(Product product) async {
    await db.collection('products').doc(product.id).update({
      'available': !product.available,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deleteProduct(BuildContext context, Product product) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Supprimer le produit ?'),
        content: Text('Voulez-vous supprimer « ${product.name} » ?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text(
              'Supprimer',
              style: TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await db.collection('products').doc(product.id).delete();
      showMessage(context, 'Produit supprimé.');
    } catch (e) {
      showMessage(context, 'Erreur : $e');
    }
  }

  void showMessage(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'YAMINA MANAGER',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 18,
                color: dark,
              ),
            ),
            Text(
              'Gâteaux Yamina',
              style: TextStyle(fontSize: 12, color: Colors.black54),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Déconnexion',
            onPressed: () => auth.signOut(),
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: brown,
        foregroundColor: Colors.white,
        onPressed: () => showProductForm(context),
        icon: const Icon(Icons.add),
        label: const Text('Ajouter un produit'),
      ),
      body: SafeArea(
        child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: db.collection('products').snapshots(),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'Impossible de lire les produits.\n${snapshot.error}',
                    textAlign: TextAlign.center,
                  ),
                ),
              );
            }

            if (!snapshot.hasData) {
              return const Center(
                child: CircularProgressIndicator(color: brown),
              );
            }

            final products = snapshot.data!.docs
                .map(Product.fromDocument)
                .toList();

            final total = products.length;
            final published =
                products.where((p) => p.available).length;
            final hidden = total - published;

            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Bonjour !',
                        style: TextStyle(
                          color: dark,
                          fontSize: 25,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 5),
                      const Text(
                        'Gérez votre boutique en toute simplicité.',
                        style: TextStyle(color: Colors.black54),
                      ),
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          statCard('Total', total, Icons.inventory_2_outlined),
                          const SizedBox(width: 8),
                          statCard(
                            'Publiés',
                            published,
                            Icons.check_circle_outline,
                          ),
                          const SizedBox(width: 8),
                          statCard(
                            'Masqués',
                            hidden,
                            Icons.visibility_off_outlined,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Mes produits',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.bold,
                          color: dark,
                        ),
                      ),
                      Text('$total produits', style: const TextStyle(color: brown)),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: products.isEmpty
                      ? const Center(
                          child: Text('Aucun produit pour le moment.'),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 90),
                          itemCount: products.length,
                          itemBuilder: (context, index) {
                            final product = products[index];

                            return Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Row(
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child: Container(
                                      width: 58,
                                      height: 58,
                                      color: const Color(0xFFF3E9DE),
                                      child: product.imageUrl.isEmpty
                                          ? const Icon(
                                              Icons.cake_outlined,
                                              color: brown,
                                              size: 28,
                                            )
                                          : Image.network(
                                              product.imageUrl,
                                              fit: BoxFit.cover,
                                              errorBuilder: (_, __, ___) =>
                                                  const Icon(
                                                Icons.broken_image_outlined,
                                                color: brown,
                                              ),
                                            ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          product.name,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            color: dark,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          '${product.price.toStringAsFixed(0)} DA',
                                          style: const TextStyle(
                                            color: brown,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          product.available ? 'Publié' : 'Masqué',
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: product.available
                                                ? Colors.green
                                                : Colors.orange,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  PopupMenuButton<String>(
                                    onSelected: (value) async {
                                      if (value == 'edit') {
                                        await showProductForm(
                                          context,
                                          product: product,
                                        );
                                      } else if (value == 'toggle') {
                                        try {
                                          await toggleProduct(product);
                                        } catch (e) {
                                          showMessage(context, 'Erreur : $e');
                                        }
                                      } else if (value == 'delete') {
                                        await deleteProduct(context, product);
                                      }
                                    },
                                    itemBuilder: (_) => [
                                      const PopupMenuItem(
                                        value: 'edit',
                                        child: Text('Modifier'),
                                      ),
                                      PopupMenuItem(
                                        value: 'toggle',
                                        child: Text(
                                          product.available ? 'Masquer' : 'Publier',
                                        ),
                                      ),
                                      const PopupMenuItem(
                                        value: 'delete',
                                        child: Text('Supprimer'),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

Widget statCard(String title, int value, IconData icon) {
  return Expanded(
    child: Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: brown, size: 23),
          const SizedBox(height: 8),
          Text(
            '$value',
            style: const TextStyle(
              fontSize: 23,
              fontWeight: FontWeight.bold,
              color: dark,
            ),
          ),
          Text(
            title,
            style: const TextStyle(fontSize: 10, color: Colors.black54),
          ),
        ],
      ),
    ),
  );
}

Future<void> showProductForm(
  BuildContext context, {
  Product? product,
}) async {
  final nameController = TextEditingController(text: product?.name ?? '');
  final categoryController =
      TextEditingController(text: product?.category ?? 'Gâteaux');
  final descriptionController =
      TextEditingController(text: product?.description ?? '');
  final priceController = TextEditingController(
    text: product == null ? '' : product.price.toStringAsFixed(0),
  );

  String imageUrl = product?.imageUrl ?? '';
  XFile? selectedImage;
  bool saving = false;
  bool uploading = false;

  Future<String> uploadImage(XFile image) async {
    final uri = Uri.parse(
      'https://api.cloudinary.com/v1_1/$cloudName/image/upload',
    );

    final request = http.MultipartRequest('POST', uri)
      ..fields['upload_preset'] = uploadPreset
      ..files.add(await http.MultipartFile.fromPath('file', image.path));

    final response = await request.send().timeout(
      const Duration(seconds: 90),
    );
    final responseText = await response.stream.bytesToString();

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('Échec du téléchargement de la photo.');
    }

    final data = jsonDecode(responseText) as Map<String, dynamic>;
    final secureUrl = data['secure_url']?.toString();

    if (secureUrl == null || secureUrl.isEmpty) {
      throw Exception('Cloudinary n’a pas retourné l’adresse de la photo.');
    }

    return secureUrl;
  }

  await showDialog(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) {
      return StatefulBuilder(
        builder: (dialogContext, refresh) {
          Future<void> chooseImage() async {
            final picker = ImagePicker();
            final image = await picker.pickImage(
              source: ImageSource.gallery,
              imageQuality: 80,
              maxWidth: 1600,
            );

            if (image != null) {
              refresh(() => selectedImage = image);
            }
          }

          Future<void> save() async {
            final name = nameController.text.trim();
            final category = categoryController.text.trim();
            final description = descriptionController.text.trim();
            final price = double.tryParse(
              priceController.text.trim().replaceAll(',', '.'),
            );

            if (name.isEmpty ||
                category.isEmpty ||
                price == null ||
                price < 0) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Vérifiez le nom, la catégorie et le prix.'),
                ),
              );
              return;
            }

            refresh(() => saving = true);

            try {
              if (selectedImage != null) {
                refresh(() => uploading = true);
                imageUrl = await uploadImage(selectedImage!);
                refresh(() => uploading = false);
              }

              final data = <String, dynamic>{
                'name': name,
                'category': category,
                'description': description,
                'price': price,
                'available': product?.available ?? true,
                'imageUrl': imageUrl,
                'updatedAt': FieldValue.serverTimestamp(),
              };

              if (product == null) {
                await db.collection('products').add(data);
              } else {
                await db.collection('products').doc(product.id).update(data);
              }

              if (dialogContext.mounted) {
                Navigator.pop(dialogContext);
              }
            } catch (e) {
              refresh(() => saving = false);
              if (dialogContext.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Erreur : $e')),
                );
              }
            }
          }

          return AlertDialog(
            backgroundColor: const Color(0xFFFFFCF8),
            title: Text(
              product == null ? 'Nouveau produit' : 'Modifier le produit',
              style: const TextStyle(color: dark),
            ),
            content: SingleChildScrollView(
              child: SizedBox(
                width: 360,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: nameController,
                      decoration: const InputDecoration(
                        labelText: 'Nom du produit',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: categoryController,
                      decoration: const InputDecoration(
                        labelText: 'Catégorie',
                        hintText: 'Ex. Gâteaux, Biscuits...',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: descriptionController,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Description',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: priceController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Prix (DA)',
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (selectedImage != null)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.file(
                          File(selectedImage!.path),
                          height: 130,
                          width: double.infinity,
                          fit: BoxFit.cover,
                        ),
                      )
                    else if (imageUrl.isNotEmpty)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.network(
                          imageUrl,
                          height: 130,
                          width: double.infinity,
                          fit: BoxFit.cover,
                        ),
                      ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: saving ? null : chooseImage,
                      icon: const Icon(Icons.photo_library_outlined),
                      label: const Text('Choisir une photo'),
                    ),
                    if (uploading)
                      const Padding(
                        padding: EdgeInsets.all(8),
                        child: LinearProgressIndicator(color: brown),
                      ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: saving
                    ? null
                    : () => Navigator.pop(dialogContext),
                child: const Text('Annuler'),
              ),
              FilledButton(
                onPressed: saving ? null : save,
                child: saving
                    ? const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Enregistrer'),
              ),
            ],
          );
        },
      );
    },
  );

  nameController.dispose();
  categoryController.dispose();
  descriptionController.dispose();
  priceController.dispose();
}
