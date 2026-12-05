import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import '../../../../app/routes.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../services/auth_state_service.dart';
import '../../../caregiver/data/repositories/caregiver_repository_impl.dart';
import '../../data/models/memory_model.dart';
import '../../data/models/relationship_node_model.dart';
import '../../data/datasources/relationship_graph_service.dart';
import '../../data/repositories/memory_repository_impl.dart';
import '../../domain/repositories/memory_repository.dart';
import '../widgets/adaptive_photo.dart';
import '../widgets/add_relationship_dialog.dart';
import '../widgets/relationship_graph_view.dart';

/// Screen implementing FE-3: Link people, places, and events
/// using a memory relationship graph.
class RelationshipMapScreen extends StatefulWidget {
  final MemoryRepository? memoryRepository;
  final String? patientId;
  final String? patientName;
  final bool animate;
  final bool readOnly;

  const RelationshipMapScreen({
    super.key,
    this.memoryRepository,
    this.patientId,
    this.patientName,
    this.animate = true,
    this.readOnly = false,
  });

  @override
  State<RelationshipMapScreen> createState() => _RelationshipMapScreenState();
}

class _RelationshipMapScreenState extends State<RelationshipMapScreen> {
  late final MemoryRepository _memoryRepository;
  final RelationshipGraphService _graphService = RelationshipGraphService();

  bool _isLoading = true;
  List<MemoryModel> _allMemories = [];
  List<RelationshipNode> _nodes = [];
  List<RelationshipEdge> _edges = [];

  RelationshipNode? _selectedNode;
  String _patientName = 'Rahim Khan';
  String _patientId = 'patient_rahim_khan';

  bool get _isPatientView =>
      widget.readOnly ||
      (Firebase.apps.isNotEmpty &&
          AuthStateService.instance.currentUserProfile?.role == 'patient');

  @override
  void initState() {
    super.initState();
    _memoryRepository = widget.memoryRepository ?? MemoryRepositoryImpl();
    if (widget.patientId != null && widget.patientId!.trim().isNotEmpty) {
      _patientId = widget.patientId!;
    } else if (_isPatientView && Firebase.apps.isNotEmpty) {
      _patientId =
          AuthStateService.instance.currentUserProfile?.uid ??
          AuthStateService.instance.currentFirebaseUser?.uid ??
          '';
    }
    if (widget.patientName != null && widget.patientName!.trim().isNotEmpty) {
      _patientName = widget.patientName!;
    } else if (_isPatientView && Firebase.apps.isNotEmpty) {
      final name =
          AuthStateService.instance.currentUserProfile?.name ??
          AuthStateService.instance.currentFirebaseUser?.displayName;
      if (name != null && name.trim().isNotEmpty) {
        _patientName = name.trim();
      }
    }

    // The demo graph is only for widget tests (no Firebase). In the real app
    // the graph is always built from the patient's saved memories.
    if (!_isPatientView && Firebase.apps.isEmpty) {
      _graphService.initializeWithDefaults();
    } else {
      _graphService.initializeFromMemories(const []);
    }
    _nodes = _graphService.nodes;
    _edges = _graphService.edges;

    // Default selected node is Ayesha (matching screenshot media_1795108410560_43b2d695.jpg)
    if (_nodes.isNotEmpty) {
      _selectedNode = _nodes.first;
    }

    _loadMemories();
  }

  Future<void> _loadMemories() async {
    if (Firebase.apps.isNotEmpty &&
        !_isPatientView &&
        (widget.patientId == null || widget.patientId!.trim().isEmpty)) {
      try {
        final firebaseUser = AuthStateService.instance.currentFirebaseUser;
        if (firebaseUser != null) {
          final patients = await CaregiverRepositoryImpl()
              .getLinkedPatientProfiles(caregiverId: firebaseUser.uid);
          if (patients.isNotEmpty) {
            _patientId = patients.first.uid;
            _patientName = patients.first.name;
          }
        }
      } catch (_) {}
    }

    final list = _patientId.isEmpty
        ? const <MemoryModel>[]
        : await _memoryRepository.getMemories(patientId: _patientId);
    if (mounted) {
      setState(() {
        _allMemories = list;
        if (_isPatientView || Firebase.apps.isNotEmpty) {
          _graphService.initializeFromMemories(list);
          _nodes = _graphService.nodes;
          _edges = _graphService.edges;
          _selectedNode = _nodes.isEmpty ? null : _nodes.first;
        }
        _isLoading = false;
      });
    }
  }

  void _onNodeSelected(RelationshipNode node) {
    setState(() {
      _selectedNode = node;
    });
  }

  void _onCenterNodeSelected() {
    setState(() => _selectedNode = null);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Showing all connections for $_patientName.',
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  List<RelationshipNode> _connectedNodesFor(RelationshipNode node) {
    final connectedIds = <String>{};
    for (final edge in _edges) {
      if (edge.sourceNodeId == node.id && edge.targetNodeId != 'center') {
        connectedIds.add(edge.targetNodeId);
      } else if (edge.targetNodeId == node.id && edge.sourceNodeId != 'center') {
        connectedIds.add(edge.sourceNodeId);
      }
    }
    return _nodes.where((n) => connectedIds.contains(n.id)).toList();
  }

  void _openAddRelationshipSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return AddRelationshipDialog(
          availableMemories: _allMemories,
          onAdd: (name, relation, type, linkedIds) async {
            if (linkedIds.isNotEmpty) {
              final memIdx = _allMemories.indexWhere(
                (m) => m.id == linkedIds.first,
              );
              if (memIdx >= 0) {
                final existing = _allMemories[memIdx];
                MemoryModel? updated;
                if (type == RelationshipNodeType.person &&
                    !existing.taggedPeople.any(
                      (p) => p.trim().toLowerCase() == name.toLowerCase(),
                    )) {
                  updated = existing.copyWith(
                    taggedPeople: [...existing.taggedPeople, name],
                  );
                } else if (type == RelationshipNodeType.place &&
                    existing.place.trim().isEmpty) {
                  updated = existing.copyWith(place: name);
                }
                if (updated != null) {
                  try {
                    await _memoryRepository.updateMemory(memory: updated);
                    _allMemories[memIdx] = updated;
                  } catch (_) {}
                }
              }
            }

            final newNode = _graphService.addNode(
              name: name,
              relation: relation,
              type: type,
              linkedMemoryIds: linkedIds,
            );

            if (!mounted) return;
            setState(() {
              _nodes = _graphService.nodes;
              _edges = _graphService.edges;
              _selectedNode = newNode;
            });

            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Linked "$name" ($relation) to relationship map!',
                ),
                backgroundColor: const Color(0xFF2EAA55),
              ),
            );
          },
        );
      },
    );
  }

  void _showLinkedMemories(RelationshipNode node) {
    final linkedMemories = _graphService.getMemoriesForNode(node, _allMemories);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.80,
          minChildSize: 0.50,
          maxChildSize: 0.94,
          expand: false,
          builder: (_, scrollController) {
            return Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      _buildNodeAvatar(node, size: 40),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${node.name} • ${node.roleOrRelation}',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: AppColors.titleNavy,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${linkedMemories.length} associated memories found',
                              style: const TextStyle(
                                fontSize: 13,
                                color: Color(0xFF64748B),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  const Divider(),
                  const SizedBox(height: 10),
                  Expanded(
                    child: linkedMemories.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.photo_library_outlined,
                                  size: 44,
                                  color: Colors.grey,
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  'No direct memories recorded for ${node.name} yet.',
                                  style: const TextStyle(
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                                const SizedBox(height: 14),
                                ElevatedButton.icon(
                                  onPressed: () {
                                    Navigator.pop(ctx);
                                    if (!_isPatientView)
                                      Navigator.pushNamed(
                                        context,
                                        AppRoutes.newMemory,
                                        arguments: {'patientId': _patientId},
                                      );
                                  },
                                  icon: const Icon(Icons.add_rounded),
                                  label: const Text('Add Memory'),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF2EAA55),
                                    foregroundColor: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          )
                        : ListView.separated(
                            controller: scrollController,
                            itemCount: linkedMemories.length,
                            separatorBuilder: (context, index) =>
                                const SizedBox(height: 14),
                            itemBuilder: (context, index) {
                              final mem = linkedMemories[index];
                              return InkWell(
                                borderRadius: BorderRadius.circular(20),
                                onTap: () {
                                  Navigator.pop(ctx);
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text('Selected "${mem.title}"'),
                                      duration: const Duration(seconds: 1),
                                    ),
                                  );
                                },
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF8FAFC),
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                      color: const Color(0xFFE2E8F0),
                                    ),
                                  ),
                                  clipBehavior: Clip.antiAlias,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      AdaptivePhoto(
                                        illustrationKey: mem.illustrationKey,
                                        localImagePath: mem.localImagePath,
                                        photoBase64: mem.photoBase64,
                                        photoUrl: mem.photoUrl,
                                        height: 250,
                                        borderRadius: 0,
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.fromLTRB(
                                          14,
                                          12,
                                          14,
                                          14,
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              mem.title,
                                              style: const TextStyle(
                                                fontSize: 17,
                                                fontWeight: FontWeight.bold,
                                                color: AppColors.titleNavy,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              [
                                                '${mem.date.year}',
                                                if (mem.place.trim().isNotEmpty)
                                                  mem.place.trim(),
                                                if (mem.taggedPeople.isNotEmpty)
                                                  mem.taggedPeople.join(', '),
                                              ].join(' • '),
                                              style: const TextStyle(
                                                fontSize: 13,
                                                color: Color(0xFF64748B),
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF062447),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF041833), Color(0xFF062447), Color(0xFF0B3566)],
          ),
        ),
        child: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Top Header Area matching media_1795108410560_43b2d695.jpg
              _buildTopHeader(),

              // 2. Center Graph Visualization
              Expanded(
                child: _isLoading
                    ? const Center(
                        child: CircularProgressIndicator(color: Colors.white),
                      )
                    : _nodes.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(28),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.hub_outlined,
                                size: 64,
                                color: Color(0xFF93C5FD),
                              ),
                              const SizedBox(height: 14),
                              Text(
                                _isPatientView
                                    ? 'Your relationship map will appear once your caregiver adds memories.'
                                    : 'No memories yet. Add memories with people and places to generate the relationship map.',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : RelationshipGraphView(
                        nodes: _nodes,
                        edges: _edges,
                        selectedNode: _selectedNode,
                        patientName: _patientName,
                        onNodeSelected: _onNodeSelected,
                        onCenterNodeSelected: _onCenterNodeSelected,
                        animate: widget.animate,
                      ),
              ),

              // 3. Bottom Entity Details Card (or Legend Bar when showing all)
              if (_selectedNode != null)
                _buildBottomCard(_selectedNode!)
              else if (_nodes.isNotEmpty)
                _buildOverviewFooter(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Back button to easily return to Life Story Hub
          GestureDetector(
            onTap: () {
              Navigator.of(context).pushReplacementNamed(
                AppRoutes.lifeStoryHub,
                arguments: {
                  'patientId': _patientId,
                  'patientName': _patientName,
                  'readOnly': _isPatientView,
                },
              );
            },
            behavior: HitTestBehavior.opaque,
            child: Container(
              width: 38,
              height: 38,
              margin: const EdgeInsets.only(right: 12, top: 2),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.arrow_back_ios_new_rounded,
                color: Colors.white,
                size: 18,
              ),
            ),
          ),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                Text(
                  'Relationship map',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    letterSpacing: -0.4,
                  ),
                ),
                SizedBox(height: 3),
                Text(
                  'Tap a node to explore connections',
                  style: TextStyle(
                    color: Color(0xFFBFDBFE),
                    fontSize: 13.5,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
          if (_selectedNode != null && _nodes.isNotEmpty)
            GestureDetector(
              onTap: () => setState(() => _selectedNode = null),
              behavior: HitTestBehavior.opaque,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.25),
                  ),
                ),
                child: const Text(
                  'Show all',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildBottomCard(RelationshipNode node) {
    final memLabel = node.memoryCount == 1 ? 'memory' : 'memories';
    final placeLabel = node.linkedCount == 1 ? 'place' : 'places';
    final personLabel = node.linkedCount == 1 ? 'person' : 'people';
    final subtitle = node.type == RelationshipNodeType.person
        ? '${node.memoryCount} $memLabel • ${node.linkedCount} $placeLabel'
        : '${node.memoryCount} $memLabel • ${node.linkedCount} $personLabel';
    final connected = _connectedNodesFor(node);

    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
            color: Colors.black26,
            blurRadius: 18,
            offset: Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Row 1: Selected Entity Info & "View" Button
              Row(
                children: [
                  _buildNodeAvatar(node, size: 48),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${node.name} • ${node.roleOrRelation}',
                          style: const TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.bold,
                            color: AppColors.titleNavy,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          style: const TextStyle(
                            fontSize: 13,
                            color: Color(0xFF64748B),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  ElevatedButton(
                    onPressed: () => _showLinkedMemories(node),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0066BD),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 10,
                      ),
                    ),
                    child: const Text(
                      'View',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13.5,
                      ),
                    ),
                  ),
                ],
              ),

              if (connected.isNotEmpty) ...[
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      const Text(
                        'Connected: ',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF64748B),
                        ),
                      ),
                      for (final other in connected) ...[
                        GestureDetector(
                          onTap: () => _onNodeSelected(other),
                          child: Container(
                            margin: const EdgeInsets.only(right: 6),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: other.primaryColor.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: other.primaryColor.withValues(
                                  alpha: 0.35,
                                ),
                              ),
                            ),
                            child: Text(
                              '${other.typeLabel}: ${other.name}',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: other.primaryColor,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 14),

              _buildLegendAndLinkRow(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOverviewFooter() {
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Showing all ${_nodes.length} connections for $_patientName. Tap any node to focus.',
                style: const TextStyle(
                  fontSize: 13,
                  color: Color(0xFF475569),
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 12),
              _buildLegendAndLinkRow(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLegendAndLinkRow() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            _buildLegendDot(const Color(0xFF2563EB), 'People'),
            const SizedBox(width: 14),
            _buildLegendDot(const Color(0xFF1E6B38), 'Places'),
            const SizedBox(width: 14),
            _buildLegendDot(const Color(0xFF58C97A), 'Events'),
          ],
        ),
        if (!_isPatientView)
          GestureDetector(
            onTap: _openAddRelationshipSheet,
            behavior: HitTestBehavior.opaque,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: const [
                Icon(
                  Icons.add_rounded,
                  color: Color(0xFF0066BD),
                  size: 19,
                ),
                SizedBox(width: 2),
                Text(
                  'Link',
                  style: TextStyle(
                    color: Color(0xFF0066BD),
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildLegendDot(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFF64748B),
            fontSize: 12.5,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildNodeAvatar(RelationshipNode node, {required double size}) {
    if (node.type == RelationshipNodeType.person) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: const Color(0xFFF1F5F9),
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0xFF2EAA55), width: 2.2),
        ),
        child: Center(
          child: Icon(
            Icons.person_rounded,
            color: const Color(0xFF2EAA55),
            size: size * 0.58,
          ),
        ),
      );
    } else if (node.type == RelationshipNodeType.place) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: const Color(0xFFE8F5E9),
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0xFF1E6B38), width: 2.2),
        ),
        child: Center(
          child: Icon(
            Icons.location_on_rounded,
            color: const Color(0xFF1E6B38),
            size: size * 0.58,
          ),
        ),
      );
    } else {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: const Color(0xFFF0FDF4),
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0xFF58C97A), width: 2.2),
        ),
        child: Center(
          child: Icon(
            Icons.celebration_rounded,
            color: const Color(0xFF2EAA55),
            size: size * 0.58,
          ),
        ),
      );
    }
  }
}
