
import 'package:flutter/material.dart';

void main() {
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
        scaffoldBackgroundColor: const Color(0xFFFAF6F0),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF96745B),
          primary: const Color(0xFF96745B),
        ),
        fontFamily: 'Roboto',
      ),
      home: const DashboardPage(),
    );
  }
}

class Product {
  String name;
  String category;
  String description;
  double price;
  bool available;

  Product({
    required this.name,
    required this.category,
    required this.description,
    required this.price,
    this.available = true,
  });
}

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  final List<Product> products = [
    Product(
      name: 'Makrout au miel',
      category: 'Pâtisseries traditionnelles',
      description: 'Makrout fait maison au miel.',
      price: 1400,
    ),
    Product(
      name: 'Baklawa aux amandes',
      category: 'Pâtisseries traditionnelles',
      description: 'Baklawa aux amandes.',
      price: 2400,
    ),
    Product(
      name: 'Sablés à la confiture',
      category: 'Biscuits',
      description: 'Sablés faits maison.',
      price: 1100,
    ),
    Product(
      name: 'Tarte aux fruits',
      category: 'Gâteaux',
      description: 'Tarte aux fruits frais.',
      price: 1900,
    ),
  ];

  int get total => products.length;
  int get published => products.where((p) => p.available).length;
  int get hidden => products.where((p) => !p.available).length;

  final Color brown = const Color(0xFF96745B);
  final Color dark = const Color(0xFF44372F);

  Future<void> showProductForm({Product? product, int? index}) async {
    final nameController = TextEditingController(
      text: product?.name ?? '',
    );
    final descriptionController = TextEditingController(
      text: product?.description ?? '',
    );
    final priceController = TextEditingController(
      text: product == null ? '' : product.price.toStringAsFixed(0),
    );

    String category = product?.category ?? 'Gâteaux';

    await showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, refreshDialog) {
            return AlertDialog(
              backgroundColor: const Color(0xFFFFFCF8),
              title: Text(
                product == null ? 'Nouveau produit' : 'Modifier le produit',
                style: TextStyle(color: dark),
              ),
              content: SingleChildScrollView(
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
                    DropdownButtonFormField<String>(
                      value: category,
                      decoration: const InputDecoration(
                        labelText: 'Catégorie',
                      ),
                      items: [
                        'Gâteaux',
                        'Biscuits',
                        'Pâtisseries traditionnelles',
                        'Pâtisseries salées',
                        'Autres',
                      ].map((item) {
                        return DropdownMenuItem(
                          value: item,
                          child: Text(item),
                        );
                      }).toList(),
                      onChanged: (value) {
                        if (value != null) {
                          refreshDialog(() => category = value);
                        }
                      },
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
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Prix (DA)',
                      ),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF3E9DE),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.photo_camera_outlined),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Ajout des photos : prochaine étape',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Annuler'),
                ),
                FilledButton(
                  onPressed: () {
                    final name = nameController.text.trim();
                    final price = double.tryParse(
                      priceController.text.trim(),
                    );

                    if (name.isEmpty || price == null || price < 0) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Vérifiez le nom et le prix.'),
                        ),
                      );
                      return;
                    }

                    setState(() {
                      if (product == null) {
                        products.add(
                          Product(
                            name: name,
                            category: category,
                            description: descriptionController.text.trim(),
                            price: price,
                          ),
                        );
                      } else {
                        product.name = name;
                        product.category = category;
                        product.description =
                            descriptionController.text.trim();
                        product.price = price;
                      }
                    });

                    Navigator.pop(dialogContext);
                  },
                  child: const Text('Enregistrer'),
                ),
              ],
            );
          },
        );
      },
    );

    nameController.dispose();
    descriptionController.dispose();
    priceController.dispose();
  }

  void deleteProduct(int index) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Supprimer le produit ?'),
        content: const Text(
          'Cette action supprimera le produit de cette liste.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () {
              setState(() => products.removeAt(index));
              Navigator.pop(dialogContext);
            },
            child: const Text(
              'Supprimer',
              style: TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );
  }

  Widget statCard(String title, int value, IconData icon) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: brown, size: 25),
            const SizedBox(height: 12),
            Text(
              '$value',
              style: TextStyle(
                fontSize: 25,
                fontWeight: FontWeight.bold,
                color: dark,
              ),
            ),
            Text(
              title,
              style: const TextStyle(
                fontSize: 11,
                color: Colors.black54,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFFFAF6F0),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'YAMINA MANAGER',
              style: TextStyle(
                color: dark,
                fontWeight: FontWeight.bold,
                fontSize: 19,
                letterSpacing: 1,
              ),
            ),
            const Text(
              'Gâteaux Yamina',
              style: TextStyle(fontSize: 12, color: Colors.black54),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: CircleAvatar(
              backgroundColor: const Color(0xFFEADCCD),
              child: Icon(Icons.cake_outlined, color: brown),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: brown,
        foregroundColor: Colors.white,
        onPressed: () => showProductForm(),
        icon: const Icon(Icons.add),
        label: const Text('Ajouter un produit'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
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
                      statCard(
                        'Total produits',
                        total,
                        Icons.inventory_2_outlined,
                      ),
                      const SizedBox(width: 10),
                      statCard(
                        'Publiés',
                        published,
                        Icons.check_circle_outline,
                      ),
                      const SizedBox(width: 10),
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
                  Text(
                    'Mes produits',
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.bold,
                      color: dark,
                    ),
                  ),
                  Text(
                    '$total produits',
                    style: TextStyle(color: brown),
                  ),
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
                          padding: const EdgeInsets.all(13),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 54,
                                height: 54,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF3E9DE),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(
                                  Icons.cake_outlined,
                                  color: brown,
                                  size: 28,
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
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: dark,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${product.price.toStringAsFixed(0)} DA',
                                      style: TextStyle(
                                        color: brown,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      product.available
                                          ? 'Publié'
                                          : 'Masqué',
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
                                onSelected: (value) {
                                  if (value == 'edit') {
                                    showProductForm(
                                      product: product,
                                      index: index,
                                    );
                                  } else if (value == 'toggle') {
                                    setState(() {
                                      product.available =
                                          !product.available;
                                    });
                                  } else if (value == 'delete') {
                                    deleteProduct(index);
                                  }
                                },
                                itemBuilder: (context) => [
                                  const PopupMenuItem(
                                    value: 'edit',
                                    child: Text('Modifier'),
                                  ),
                                  PopupMenuItem(
                                    value: 'toggle',
                                    child: Text(
                                      product.available
                                          ? 'Masquer'
                                          : 'Publier',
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
        ),
      ),
    );
  }
}
