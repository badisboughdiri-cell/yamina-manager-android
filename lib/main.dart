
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
const gold = Color(0xFFC49A65);
const palePink = Color(0xFFF4E5DF);

const categories = [
  'Gâteaux Traditionnels',
  'Biscuits',
  'Salé',
  'Assortiments',
];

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
          surface: cream,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: cream,
          foregroundColor: dark,
          elevation: 0,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFFFFFCF8),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 15,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(15),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(15),
            borderSide: const BorderSide(color: Color(0xFFEDE2D8)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(15),
            borderSide: const BorderSide(color: brown, width: 1.5),
          ),
        ),
      ),
      home: const AuthGate(),
    );
  }
}

// --------------------------------------------------
// AUTHENTICATION
// --------------------------------------------------

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: auth.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const LoadingPage();
        }

        final user = snapshot.data;

        if (user == null) {
          return const LoginPage();
        }

        return ManagerGate(
          key: ValueKey(user.uid),
          user: user,
        );
      },
    );
  }
}

class ManagerGate extends StatefulWidget {
  final User user;

  const ManagerGate({
    super.key,
    required this.user,
  });

  @override
  State<ManagerGate> createState() => _ManagerGateState();
}

class _ManagerGateState extends State<ManagerGate> {
  late Future<bool> managerCheck;

  @override
  void initState() {
    super.initState();
    managerCheck = checkManager();
  }

  Future<bool> checkManager() async {
    final doc = await db
        .collection('managers')
        .doc(widget.user.uid)
        .get();

    return doc.exists && doc.data()?['active'] == true;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: managerCheck,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const LoadingPage();
        }

        if (snapshot.hasError) {
          return ErrorPage(
            message: 'Impossible de vérifier les autorisations.',
            onRetry: () => auth.signOut(),
          );
        }

        if (snapshot.data != true) {
          return ErrorPage(
            message: 'Ce compte n’est pas autorisé à gérer la boutique.',
            onRetry: () => auth.signOut(),
          );
        }

        return const DashboardPage();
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
              const Icon(
                Icons.lock_outline,
                size: 48,
                color: brown,
              ),
              const SizedBox(height: 16),
              Text(
                message,
                textAlign: TextAlign.center,
              ),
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

// --------------------------------------------------
// LOGIN
// --------------------------------------------------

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
      setState(() {
        error = 'Veuillez saisir votre email et mot de passe.';
      });
      return;
    }

    setState(() {
      loading = true;
      error = null;
    });

    String? loginError;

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
        loginError = 'Compte non autorisé.';
      }
    } on FirebaseAuthException catch (e) {
      if (e.code == 'user-not-found' ||
          e.code == 'wrong-password' ||
          e.code == 'invalid-credential') {
        loginError = 'Email ou mot de passe incorrect.';
      } else if (e.code == 'invalid-email') {
        loginError = 'Adresse email invalide.';
      } else {
        loginError = e.message ?? 'Erreur de connexion.';
      }
    } catch (e) {
      loginError = e.toString().replaceFirst('Exception: ', '');
    }

    if (!mounted) return;

    setState(() {
      loading = false;
      error = loginError;
    });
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
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFFFAF6F0),
              Color(0xFFF2E3D8),
              Color(0xFFFFF9F4),
            ],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(25),
              child: Column(
                children: [
                  Container(
                    height: 94,
                    width: 94,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: const Color(0xFFEADCCD),
                        width: 3,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: brown.withOpacity(0.12),
                          blurRadius: 22,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.cake_outlined,
                      size: 48,
                      color: brown,
                    ),
                  ),
                  const SizedBox(height: 22),
                  const Text(
                    'YAMINA',
                    style: TextStyle(
                      fontSize: 31,
                      fontWeight: FontWeight.w800,
                      color: dark,
                      letterSpacing: 3,
                    ),
                  ),
                  const Text(
                    'MANAGER · SWEET BOUTIQUE',
                    style: TextStyle(
                      color: brown,
                      fontSize: 11,
                      letterSpacing: 2,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 9),
                  const Text(
                    'La douceur commence ici ♡',
                    style: TextStyle(
                      color: Color(0xFF96745B),
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                  const SizedBox(height: 40),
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
                          setState(() {
                            hidePassword = !hidePassword;
                          });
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
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.red),
                    ),
                  ],
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: FilledButton(
                      onPressed: loading ? null : login,
                      style: FilledButton.styleFrom(
                        backgroundColor: brown,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: loading
                          ? const SizedBox(
                              height: 22,
                              width: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text(
                              'Se connecter',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// --------------------------------------------------
// PRODUCT MODEL
// --------------------------------------------------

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
      category: (data['category'] ?? categories.first).toString(),
      description: (data['description'] ?? '').toString(),
      price: (data['price'] as num?)?.toDouble() ?? 0,
      available: data['available'] == true,
      imageUrl: (data['imageUrl'] ?? '').toString(),
    );
  }
}

// --------------------------------------------------
// DASHBOARD
// --------------------------------------------------

class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key});

  void showMessage(BuildContext context, String message) {
    if (!context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        backgroundColor: dark,
      ),
    );
  }

  Future<void> openProductForm(
    BuildContext context, {
    Product? product,
  }) async {
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ProductFormDialog(product: product),
    );

    if (!context.mounted) return;

    if (saved == true) {
      showMessage(
        context,
        product == null
            ? 'Produit ajouté avec succès ♡'
            : 'Produit modifié avec succès ♡',
      );
    }
  }

  Future<void> toggleProduct(
    BuildContext context,
    Product product,
  ) async {
    try {
      await db.collection('products').doc(product.id).update({
        'available': !product.available,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      if (!context.mounted) return;

      showMessage(
        context,
        product.available
            ? 'Produit masqué.'
            : 'Produit publié.',
      );
    } catch (e) {
      if (!context.mounted) return;
      showMessage(context, 'Erreur : $e');
    }
  }

  Future<void> deleteProduct(
    BuildContext context,
    Product product,
  ) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Supprimer le produit ?'),
        content: Text(
          'Voulez-vous supprimer « ${product.name} » ?',
        ),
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

      if (!context.mounted) return;
      showMessage(context, 'Produit supprimé.');
    } catch (e) {
      if (!context.mounted) return;
      showMessage(context, 'Erreur : $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 18,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'YAMINA',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 19,
                letterSpacing: 1.5,
                color: dark,
              ),
            ),
            Text(
              'SWEET BOUTIQUE MANAGER',
              style: TextStyle(
                fontSize: 9,
                letterSpacing: 1.2,
                color: brown,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Déconnexion',
            onPressed: () => auth.signOut(),
            icon: const Icon(Icons.logout_rounded),
          ),
          const SizedBox(width: 8),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: brown,
        foregroundColor: Colors.white,
        elevation: 5,
        onPressed: () => openProductForm(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          'Ajouter un produit',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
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

            products.sort(
              (a, b) => a.name.toLowerCase().compareTo(
                    b.name.toLowerCase(),
                  ),
            );

            final total = products.length;
            final published =
                products.where((p) => p.available).length;
            final hidden = total - published;

            return Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
                    children: [
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(24),
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              Color(0xFFEEDCC9),
                              Color(0xFFF8EDE4),
                              Color(0xFFEAD7CA),
                            ],
                          ),
                        ),
                        child: Stack(
                          children: [
                            Positioned(
                              right: 0,
                              bottom: 0,
                              child: Icon(
                                Icons.auto_awesome,
                                size: 55,
                                color: brown.withOpacity(0.16),
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'BONJOUR ! ♡',
                                  style: TextStyle(
                                    color: brown,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 2,
                                    fontSize: 11,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                const Text(
                                  'Bienvenue chez Yamina',
                                  style: TextStyle(
                                    color: dark,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 23,
                                  ),
                                ),
                                const SizedBox(height: 7),
                                Text(
                                  'Votre boutique, votre passion, votre douceur.',
                                  style: TextStyle(
                                    color: dark.withOpacity(0.72),
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      const Text(
                        'Vue d’ensemble',
                        style: TextStyle(
                          color: dark,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          statCard(
                            'Total',
                            total,
                            Icons.inventory_2_outlined,
                            const Color(0xFFEADCCD),
                          ),
                          const SizedBox(width: 9),
                          statCard(
                            'Publiés',
                            published,
                            Icons.check_circle_outline,
                            const Color(0xFFE3EDE1),
                          ),
                          const SizedBox(width: 9),
                          statCard(
                            'Masqués',
                            hidden,
                            Icons.visibility_off_outlined,
                            const Color(0xFFF4E5DF),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Mes créations',
                            style: TextStyle(
                              color: dark,
                              fontWeight: FontWeight.bold,
                              fontSize: 19,
                            ),
                          ),
                          Text(
                            '$total produits',
                            style: const TextStyle(
                              color: brown,
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (products.isEmpty)
                        Container(
                          padding: const EdgeInsets.all(30),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Column(
                            children: [
                              Icon(
                                Icons.cake_outlined,
                                size: 48,
                                color: brown,
                              ),
                              SizedBox(height: 12),
                              Text(
                                'Vos créations apparaîtront ici.',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: dark),
                              ),
                              SizedBox(height: 5),
                              Text(
                                'Ajoutez votre premier produit ♡',
                                style: TextStyle(
                                  color: brown,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        ...products.map(
                          (product) => ProductCard(
                            product: product,
                            onEdit: () => openProductForm(
                              context,
                              product: product,
                            ),
                            onToggle: () => toggleProduct(
                              context,
                              product,
                            ),
                            onDelete: () => deleteProduct(
                              context,
                              product,
                            ),
                          ),
                        ),
                    ],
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

Widget statCard(
  String title,
  int value,
  IconData icon,
  Color tint,
) {
  return Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 14,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: const Color(0xFFF0E7DF)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 34,
            width: 34,
            decoration: BoxDecoration(
              color: tint,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, color: brown, size: 19),
          ),
          const SizedBox(height: 10),
          Text(
            '$value',
            style: const TextStyle(
              color: dark,
              fontSize: 23,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            title,
            maxLines: 1,
            style: const TextStyle(
              color: brown,
              fontSize: 10,
            ),
          ),
        ],
      ),
    ),
  );
}

// --------------------------------------------------
// PRODUCT CARD
// --------------------------------------------------

class ProductCard extends StatelessWidget {
  final Product product;
  final VoidCallback onEdit;
  final VoidCallback onToggle;
  final VoidCallback onDelete;

  const ProductCard({
    super.key,
    required this.product,
    required this.onEdit,
    required this.onToggle,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: const Color(0xFFF0E7DF)),
        boxShadow: [
          BoxShadow(
            color: brown.withOpacity(0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(13),
            child: Container(
              width: 76,
              height: 76,
              color: const Color(0xFFF8F0E9),
              child: product.imageUrl.isEmpty
                  ? const Icon(
                      Icons.cake_outlined,
                      color: brown,
                      size: 30,
                    )
                  : Image.network(
                      product.imageUrl,
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => const Icon(
                        Icons.broken_image_outlined,
                        color: brown,
                      ),
                    ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  product.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: dark,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  product.category,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.black54,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  '${product.price.toStringAsFixed(0)} DA',
                  style: const TextStyle(
                    color: brown,
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 5),
                Row(
                  children: [
                    Icon(
                      product.available
                          ? Icons.circle
                          : Icons.circle_outlined,
                      size: 8,
                      color: product.available
                          ? Colors.green
                          : Colors.orange,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      product.available ? 'Publié' : 'Masqué',
                      style: TextStyle(
                        color: product.available
                            ? Colors.green.shade700
                            : Colors.orange.shade800,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          PopupMenuButton<String>(
            icon: const Icon(
              Icons.more_vert,
              color: brown,
            ),
            onSelected: (value) {
              if (value == 'edit') onEdit();
              if (value == 'toggle') onToggle();
              if (value == 'delete') onDelete();
            },
            itemBuilder: (_) => [
              const PopupMenuItem(
                value: 'edit',
                child: Row(
                  children: [
                    Icon(Icons.edit_outlined, size: 19),
                    SizedBox(width: 10),
                    Text('Modifier'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'toggle',
                child: Row(
                  children: [
                    Icon(
                      product.available
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      size: 19,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      product.available ? 'Masquer' : 'Publier',
                    ),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'delete',
                child: Row(
                  children: [
                    Icon(
                      Icons.delete_outline,
                      color: Colors.red,
                      size: 19,
                    ),
                    SizedBox(width: 10),
                    Text(
                      'Supprimer',
                      style: TextStyle(color: Colors.red),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// --------------------------------------------------
// PRODUCT FORM DIALOG
// --------------------------------------------------

class ProductFormDialog extends StatefulWidget {
  final Product? product;

  const ProductFormDialog({
    super.key,
    this.product,
  });

  @override
  State<ProductFormDialog> createState() =>
      _ProductFormDialogState();
}

class _ProductFormDialogState extends State<ProductFormDialog> {
  final formKey = GlobalKey<FormState>();

  late final TextEditingController nameController;
  late final TextEditingController descriptionController;
  late final TextEditingController priceController;

  late String selectedCategory;

  String imageUrl = '';
  XFile? selectedImage;

  bool saving = false;
  bool uploading = false;
  String? formError;

  @override
  void initState() {
    super.initState();

    final product = widget.product;

    nameController = TextEditingController(
      text: product?.name ?? '',
    );

    descriptionController = TextEditingController(
      text: product?.description ?? '',
    );

    priceController = TextEditingController(
      text: product == null
          ? ''
          : product.price.toStringAsFixed(0),
    );

    imageUrl = product?.imageUrl ?? '';

    selectedCategory = categories.contains(product?.category)
        ? product!.category
        : categories.first;
  }

  @override
  void dispose() {
    nameController.dispose();
    descriptionController.dispose();
    priceController.dispose();
    super.dispose();
  }

  Future<String> uploadImage(XFile image) async {
    final uri = Uri.parse(
      'https://api.cloudinary.com/v1_1/$cloudName/image/upload',
    );

    final request = http.MultipartRequest('POST', uri)
      ..fields['upload_preset'] = uploadPreset
      ..files.add(
        await http.MultipartFile.fromPath('file', image.path),
      );

    final response = await request.send().timeout(
      const Duration(seconds: 90),
    );

    final responseText = await response.stream.bytesToString();

    if (response.statusCode < 200 ||
        response.statusCode >= 300) {
      throw Exception(
        'Échec du téléchargement de la photo.',
      );
    }

    final data = jsonDecode(responseText)
        as Map<String, dynamic>;

    final secureUrl = data['secure_url']?.toString();

    if (secureUrl == null || secureUrl.isEmpty) {
      throw Exception(
        'Cloudinary n’a pas retourné l’adresse de la photo.',
      );
    }

    return secureUrl;
  }

  Future<void> chooseImage() async {
    if (saving) return;

    try {
      final picker = ImagePicker();

      final image = await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 1600,
      );

      if (!mounted) return;

      if (image != null) {
        setState(() {
          selectedImage = image;
          formError = null;
        });
      }
    } catch (e) {
      if (!mounted) return;

      setState(() {
        formError = 'Impossible de sélectionner cette image.';
      });
    }
  }

  Future<void> saveProduct() async {
    if (saving) return;

    if (!formKey.currentState!.validate()) return;

    setState(() {
      saving = true;
      formError = null;
    });

    try {
      final name = nameController.text.trim();
      final description = descriptionController.text.trim();

      final price = double.parse(
        priceController.text.trim().replaceAll(',', '.'),
      );

      if (selectedImage != null) {
        if (!mounted) return;

        setState(() {
          uploading = true;
        });

        final uploadedUrl = await uploadImage(selectedImage!);

        if (!mounted) return;

        imageUrl = uploadedUrl;

        setState(() {
          uploading = false;
        });
      }

      final data = <String, dynamic>{
        'name': name,
        'category': selectedCategory,
        'description': description,
        'price': price,
        'available': widget.product?.available ?? true,
        'imageUrl': imageUrl,
        'updatedAt': FieldValue.serverTimestamp(),
      };

      if (widget.product == null) {
        await db.collection('products').add(data);
      } else {
        await db
            .collection('products')
            .doc(widget.product!.id)
            .update(data);
      }

      if (!mounted) return;

      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;

      setState(() {
        saving = false;
        uploading = false;
        formError = 'Erreur : $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.product != null;

    return PopScope(
      canPop: !saving,
      child: AlertDialog(
        backgroundColor: const Color(0xFFFFFCF8),
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(25),
        ),
        titlePadding: const EdgeInsets.fromLTRB(22, 22, 22, 8),
        contentPadding: const EdgeInsets.fromLTRB(22, 12, 22, 8),
        actionsPadding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        title: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: palePink,
                borderRadius: BorderRadius.circular(13),
              ),
              child: const Icon(
                Icons.cake_outlined,
                color: brown,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                isEditing
                    ? 'Modifier le produit'
                    : 'Nouvelle création',
                style: const TextStyle(
                  color: dark,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 380,
          child: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Les informations du produit',
                    style: TextStyle(
                      color: brown,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 13),
                  TextFormField(
                    controller: nameController,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Nom du produit',
                      prefixIcon: Icon(Icons.cake_outlined),
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Saisissez le nom du produit.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: selectedCategory,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Catégorie',
                      prefixIcon: Icon(Icons.category_outlined),
                    ),
                    items: categories.map((category) {
                      return DropdownMenuItem<String>(
                        value: category,
                        child: Text(
                          category,
                          overflow: TextOverflow.ellipsis,
                        ),
                      );
                    }).toList(),
                    onChanged: saving
                        ? null
                        : (value) {
                            if (value == null) return;

                            setState(() {
                              selectedCategory = value;
                            });
                          },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: descriptionController,
                    textCapitalization: TextCapitalization.sentences,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Description',
                      prefixIcon: Icon(Icons.notes_outlined),
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: priceController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Prix (DA)',
                      prefixIcon: Icon(Icons.payments_outlined),
                    ),
                    validator: (value) {
                      final price = double.tryParse(
                        (value ?? '').trim().replaceAll(',', '.'),
                      );

                      if (price == null || price < 0) {
                        return 'Saisissez un prix valide.';
                      }

                      return null;
                    },
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'Photo du produit',
                    style: TextStyle(
                      color: brown,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 9),
                  Container(
                    height: 155,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF6EDE5),
                      borderRadius: BorderRadius.circular(17),
                      border: Border.all(
                        color: const Color(0xFFEADCCD),
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: selectedImage != null
                        ? Image.file(
                            File(selectedImage!.path),
                            fit: BoxFit.contain,
                            errorBuilder: (_, __, ___) => const Icon(
                              Icons.broken_image_outlined,
                              color: brown,
                              size: 35,
                            ),
                          )
                        : imageUrl.isNotEmpty
                            ? Image.network(
                                imageUrl,
                                fit: BoxFit.contain,
                                errorBuilder: (_, __, ___) =>
                                    const Icon(
                                  Icons.broken_image_outlined,
                                  color: brown,
                                  size: 35,
                                ),
                              )
                            : const Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.add_photo_alternate_outlined,
                                    size: 40,
                                    color: brown,
                                  ),
                                  SizedBox(height: 8),
                                  Text(
                                    'Ajoutez une belle photo',
                                    style: TextStyle(
                                      color: brown,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: saving ? null : chooseImage,
                    icon: const Icon(Icons.photo_library_outlined),
                    label: const Text('Choisir une photo'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: brown,
                      side: const BorderSide(color: brown),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                  if (uploading) ...[
                    const SizedBox(height: 12),
                    const LinearProgressIndicator(color: brown),
                    const SizedBox(height: 5),
                    const Text(
                      'Téléchargement de la photo...',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: brown,
                        fontSize: 11,
                      ),
                    ),
                  ],
                  if (formError != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      formError!,
                      style: const TextStyle(
                        color: Colors.red,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: saving
                ? null
                : () => Navigator.of(context).pop(false),
            child: const Text(
              'Annuler',
              style: TextStyle(color: brown),
            ),
          ),
          FilledButton.icon(
            onPressed: saving ? null : saveProduct,
            icon: saving
                ? const SizedBox(
                    width: 17,
                    height: 17,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.check_rounded, size: 18),
            label: Text(
              saving ? 'Enregistrement...' : 'Enregistrer',
            ),
            style: FilledButton.styleFrom(
              backgroundColor: brown,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
