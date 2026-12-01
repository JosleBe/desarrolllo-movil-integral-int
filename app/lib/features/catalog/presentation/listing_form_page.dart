import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/widgets/async_state_views.dart';
import '../../auth/presentation/providers/auth_controller.dart';
import '../domain/catalog_enums.dart';
import '../domain/listing.dart';
import '../domain/listing_repository.dart';
import 'providers/listing_actions.dart';
import 'widgets/listing_image.dart';

/// Formulario para crear (HU-06) o editar (HU-07) una publicación, con
/// precios por periodo (HU-08) y una galería mock (HU-09).
///
/// Si [listing] es `null` es creación; si no, edición.
class ListingFormPage extends ConsumerStatefulWidget {
  const ListingFormPage({this.listing, super.key});

  final Listing? listing;

  bool get isEditing => listing != null;

  @override
  ConsumerState<ListingFormPage> createState() => _ListingFormPageState();
}

class _ListingFormPageState extends ConsumerState<ListingFormPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _lateFeeController;

  late Category _category;
  late ItemCondition _condition;
  late Map<RentalPeriod, double> _prices;
  late List<String> _imageUrls;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final listing = widget.listing;
    _titleController = TextEditingController(text: listing?.title ?? '');
    _descriptionController = TextEditingController(
      text: listing?.description ?? '',
    );
    _lateFeeController = TextEditingController(
      text: (listing?.lateFeePerDay ?? 25).toStringAsFixed(0),
    );
    _category = listing?.category ?? Category.calculator;
    _condition = listing?.condition ?? ItemCondition.good;
    _prices = {
      for (final option in listing?.prices ?? const <PriceOption>[])
        option.period: option.amount,
    };
    _imageUrls = List<String>.from(listing?.imageUrls ?? const []);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _lateFeeController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_prices.isEmpty) {
      _showMessage('Agrega al menos un periodo con su precio');
      return;
    }

    final draft = ListingDraft(
      title: _titleController.text,
      description: _descriptionController.text,
      category: _category,
      condition: _condition,
      prices: _prices.entries
          .map((e) => PriceOption(period: e.key, amount: e.value))
          .toList(),
      imageUrls: _imageUrls,
      lateFeePerDay: double.tryParse(_lateFeeController.text.trim()) ?? 0,
    );

    setState(() => _saving = true);
    final actions = ref.read(listingActionsProvider);
    final navigator = Navigator.of(context);
    try {
      if (widget.isEditing) {
        await actions.update(widget.listing!.id, draft);
      } else {
        await actions.create(draft);
      }
      if (!mounted) return;
      _showMessage(
        widget.isEditing ? 'Publicación actualizada' : 'Publicación creada',
      );
      navigator.pop();
    } on Exception catch (e) {
      _showMessage(e.toString().replaceFirst('CatalogException: ', ''));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    // HU-06: sin permiso de Vendedor activo se deniega el acceso.
    final canSell =
        ref.watch(authControllerProvider).user?.permissions.seller ?? false;
    if (!canSell) {
      return Scaffold(
        appBar: AppBar(title: const Text('Publicar')),
        body: const AppEmptyView(
          icon: Icons.lock_outline_rounded,
          title: 'Acceso denegado',
          message:
              'Necesitas el permiso de Vendedor activo para publicar o '
              'editar artículos.',
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.isEditing ? 'Editar publicación' : 'Nueva publicación',
        ),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextFormField(
                      controller: _titleController,
                      enabled: !_saving,
                      decoration: const InputDecoration(
                        labelText: 'Nombre del útil *',
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Ingresa un nombre'
                          : null,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _descriptionController,
                      enabled: !_saving,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Descripción *',
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Ingresa una descripción'
                          : null,
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<Category>(
                      initialValue: _category,
                      decoration: const InputDecoration(labelText: 'Categoría'),
                      items: Category.values
                          .map(
                            (c) => DropdownMenuItem(
                              value: c,
                              child: Text(c.label),
                            ),
                          )
                          .toList(),
                      onChanged: _saving
                          ? null
                          : (v) => setState(() => _category = v!),
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<ItemCondition>(
                      initialValue: _condition,
                      decoration: const InputDecoration(
                        labelText: 'Estado del artículo',
                      ),
                      items: ItemCondition.values
                          .map(
                            (c) => DropdownMenuItem(
                              value: c,
                              child: Text(c.label),
                            ),
                          )
                          .toList(),
                      onChanged: _saving
                          ? null
                          : (v) => setState(() => _condition = v!),
                    ),
                    const SizedBox(height: 24),
                    _PricesEditor(
                      prices: _prices,
                      enabled: !_saving,
                      onChanged: (prices) => setState(() => _prices = prices),
                    ),
                    const SizedBox(height: 24),
                    TextFormField(
                      controller: _lateFeeController,
                      enabled: !_saving,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Cargo por día de retraso',
                        prefixText: '\$ ',
                        helperText:
                            'Se cobra automáticamente si la devolución es tardía.',
                      ),
                      validator: (v) {
                        final amount = double.tryParse(v?.trim() ?? '');
                        if (amount == null || amount < 0) {
                          return 'Ingresa 0 o un monto válido';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 24),
                    _GalleryEditor(
                      imageUrls: _imageUrls,
                      category: _category,
                      enabled: !_saving,
                      onChanged: (urls) => setState(() => _imageUrls = urls),
                    ),
                    const SizedBox(height: 32),
                    FilledButton(
                      onPressed: _saving ? null : _save,
                      child: _saving
                          ? const SizedBox.square(
                              dimension: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(
                              widget.isEditing ? 'Guardar cambios' : 'Publicar',
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Editor de precios por periodo (HU-08). Permite activar hora/día/semana
/// y fijar un monto para cada uno.
class _PricesEditor extends StatelessWidget {
  const _PricesEditor({
    required this.prices,
    required this.enabled,
    required this.onChanged,
  });

  final Map<RentalPeriod, double> prices;
  final bool enabled;
  final ValueChanged<Map<RentalPeriod, double>> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Precios por periodo *',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 4),
        Text(
          'Activa al menos un periodo e indica su precio en MXN.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 8),
        ...RentalPeriod.values.map((period) {
          final active = prices.containsKey(period);
          return Row(
            children: [
              Checkbox(
                value: active,
                onChanged: enabled
                    ? (checked) {
                        final next = Map<RentalPeriod, double>.from(prices);
                        if (checked ?? false) {
                          next[period] = 0;
                        } else {
                          next.remove(period);
                        }
                        onChanged(next);
                      }
                    : null,
              ),
              Expanded(child: Text(period.label)),
              SizedBox(
                width: 140,
                child: TextFormField(
                  enabled: enabled && active,
                  initialValue: active && prices[period]! > 0
                      ? prices[period]!.toStringAsFixed(0)
                      : '',
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    prefixText: '\$ ',
                    hintText: '0',
                    isDense: true,
                  ),
                  onChanged: (value) {
                    final amount = double.tryParse(value) ?? 0;
                    final next = Map<RentalPeriod, double>.from(prices);
                    next[period] = amount;
                    onChanged(next);
                  },
                  validator: (value) {
                    if (!active) return null;
                    final amount = double.tryParse(value ?? '');
                    if (amount == null || amount <= 0) return 'Precio > 0';
                    return null;
                  },
                ),
              ),
            ],
          );
        }),
      ],
    );
  }
}

/// Editor de galería (HU-09): elige varias fotos de la galería del
/// dispositivo, las comprime al seleccionarlas (calidad y tamaño máximos),
/// muestra una vista previa antes de guardar y permite quitar cualquiera.
///
/// El almacenamiento en la nube (RNF-06) lo resuelve el backend al guardar;
/// aquí solo se conservan las rutas locales.
class _GalleryEditor extends StatefulWidget {
  const _GalleryEditor({
    required this.imageUrls,
    required this.category,
    required this.enabled,
    required this.onChanged,
  });

  static const int maxImages = 8;

  final List<String> imageUrls;
  final Category category;
  final bool enabled;
  final ValueChanged<List<String>> onChanged;

  @override
  State<_GalleryEditor> createState() => _GalleryEditorState();
}

class _GalleryEditorState extends State<_GalleryEditor> {
  final ImagePicker _picker = ImagePicker();
  bool _picking = false;

  Future<void> _pick() async {
    final remaining = _GalleryEditor.maxImages - widget.imageUrls.length;
    if (remaining <= 0) return;
    setState(() => _picking = true);
    try {
      final files = await _picker.pickMultiImage(
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 80,
        limit: remaining,
      );
      if (files.isEmpty) return;
      widget.onChanged([
        ...widget.imageUrls,
        ...files.take(remaining).map((f) => f.path),
      ]);
    } on Exception {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('No pudimos abrir tus fotos. Revisa los permisos.'),
          ),
        );
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  void _remove(int index) {
    widget.onChanged(List<String>.from(widget.imageUrls)..removeAt(index));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final urls = widget.imageUrls;
    final canAdd =
        widget.enabled && !_picking && urls.length < _GalleryEditor.maxImages;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Fotos del artículo', style: theme.textTheme.titleMedium),
        const SizedBox(height: 4),
        Text(
          'Hasta ${_GalleryEditor.maxImages} fotos. Se optimizan '
          'automáticamente. La primera será la portada.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 104,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              _AddPhotoTile(onTap: canAdd ? _pick : null, busy: _picking),
              for (var i = 0; i < urls.length; i++)
                _PhotoTile(
                  source: urls[i],
                  category: widget.category,
                  index: i,
                  cover: i == 0,
                  onRemove: widget.enabled ? () => _remove(i) : null,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _AddPhotoTile extends StatelessWidget {
  const _AddPhotoTile({required this.onTap, required this.busy});

  final VoidCallback? onTap;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(right: 10),
      child: Semantics(
        button: true,
        label: 'Agregar foto',
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Container(
            width: 104,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: scheme.primary, width: 1.6),
              color: scheme.primaryContainer.withValues(alpha: 0.4),
            ),
            child: busy
                ? const Center(
                    child: SizedBox.square(
                      dimension: 22,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.add_a_photo_outlined, color: scheme.primary),
                      const SizedBox(height: 6),
                      Text(
                        'Agregar',
                        style: TextStyle(
                          color: scheme.primary,
                          fontWeight: FontWeight.w700,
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

class _PhotoTile extends StatelessWidget {
  const _PhotoTile({
    required this.source,
    required this.category,
    required this.index,
    required this.cover,
    required this.onRemove,
  });

  final String source;
  final Category category;
  final int index;
  final bool cover;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 10),
      child: SizedBox(
        width: 104,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: ListingImage(
                source: source,
                category: category,
                semanticLabel: 'Foto ${index + 1}',
              ),
            ),
            if (cover)
              Positioned(
                left: 6,
                bottom: 6,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    child: Text(
                      'Portada',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            Positioned(
              right: 2,
              top: 2,
              child: IconButton.filled(
                tooltip: 'Quitar foto ${index + 1}',
                visualDensity: VisualDensity.compact,
                style: IconButton.styleFrom(
                  backgroundColor: Colors.black.withValues(alpha: 0.65),
                  foregroundColor: Colors.white,
                  minimumSize: const Size(32, 32),
                ),
                icon: const Icon(Icons.close, size: 16),
                onPressed: onRemove,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
