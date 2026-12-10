// Module 4 data isolation: a caregiver linked to two patients must only ever
// see, and save into, the life story of the patient they opened.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cognicare_ai/features/life_story/data/datasources/recall_prompt_service.dart';
import 'package:cognicare_ai/features/life_story/data/datasources/relationship_graph_service.dart';
import 'package:cognicare_ai/features/life_story/data/models/memory_model.dart';
import 'package:cognicare_ai/features/life_story/data/patient_scope.dart';
import 'package:cognicare_ai/features/life_story/domain/repositories/memory_repository.dart';
import 'package:cognicare_ai/features/life_story/presentation/screens/life_story_hub_screen.dart';
import 'package:cognicare_ai/features/life_story/presentation/screens/life_timeline_screen.dart';
import 'package:cognicare_ai/features/life_story/presentation/screens/memory_library_screen.dart';
import 'package:cognicare_ai/features/life_story/presentation/screens/new_memory_screen.dart';
import 'package:cognicare_ai/features/life_story/presentation/screens/relationship_map_screen.dart';

const patientA = 'patient-A';
const patientB = 'patient-B';

/// A fake Firestore: memories stored per patient, plus a log of every
/// patient id that was read or written.
class _PerPatientRepository implements MemoryRepository {
  final Map<String, List<MemoryModel>> store = {
    patientA: [
      MemoryModel(
        id: 'a1',
        patientId: patientA,
        title: 'Wedding in Lahore',
        date: DateTime(1985, 4, 12),
        place: 'Lahore',
        era: 'Adulthood',
        taggedPeople: const ['Ayesha'],
        createdAt: DateTime(2024, 1, 1),
      ),
    ],
  };
  final List<String> reads = [];
  final List<String> writes = [];

  @override
  Future<List<MemoryModel>> getMemories({required String patientId}) async {
    reads.add(patientId);
    return List.of(store[patientId] ?? const []);
  }

  @override
  Future<MemoryModel> addMemory({required MemoryModel memory}) async {
    writes.add(memory.patientId);
    (store[memory.patientId] ??= []).add(memory);
    return memory;
  }

  @override
  Future<void> updateMemory({required MemoryModel memory}) async =>
      writes.add(memory.patientId);

  @override
  Future<void> deleteMemory({
    required String memoryId,
    required String patientId,
  }) async => writes.add(patientId);
}

Widget _app(Widget home) => MaterialApp(home: home);

void main() {
  late _PerPatientRepository repo;
  setUp(() => repo = _PerPatientRepository());

  group('PatientScope', () {
    test('uses the patient that was opened, never a guess', () {
      expect(PatientScope.resolve(patientB), patientB);
      expect(PatientScope.resolve('  $patientA '), patientA);
    });
  });

  testWidgets('patient B (new, linked to the same caregiver) sees none of '
      "patient A's memories", (tester) async {
    await tester.pumpWidget(_app(LifeStoryHubScreen(
      patientId: patientB,
      patientName: 'Bilal',
      memoryRepository: repo,
    )));
    await tester.pumpAndSettle();

    expect(find.text('Wedding in Lahore'), findsNothing);
    expect(find.textContaining('No memories yet'), findsOneWidget);
    expect(repo.reads, everyElement(patientB));
  });

  testWidgets('switching A -> B -> A shows each patient their own data', (
    tester,
  ) async {
    Future<void> open(String id, String name) async {
      await tester.pumpWidget(_app(LifeStoryHubScreen(
        key: ValueKey(id),
        patientId: id,
        patientName: name,
        memoryRepository: repo,
      )));
      await tester.pumpAndSettle();
    }

    await open(patientA, 'Ahmed');
    expect(find.text('Wedding in Lahore'), findsOneWidget);

    await open(patientB, 'Bilal');
    expect(find.text('Wedding in Lahore'), findsNothing);

    await open(patientA, 'Ahmed');
    expect(find.text('Wedding in Lahore'), findsOneWidget);
    expect(repo.reads, [patientA, patientB, patientA]);
  });

  testWidgets('library, timeline and relationship map for B read only B', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_app(MemoryLibraryScreen(
      patientId: patientB,
      memoryRepository: repo,
    )));
    await tester.pumpAndSettle();
    expect(find.text('Wedding in Lahore'), findsNothing);

    await tester.pumpWidget(_app(LifeTimelineScreen(
      patientId: patientB,
      memoryRepository: repo,
    )));
    await tester.pumpAndSettle();
    expect(find.text('Wedding in Lahore'), findsNothing);

    await tester.pumpWidget(_app(RelationshipMapScreen(
      patientId: patientB,
      memoryRepository: repo,
      animate: false,
    )));
    await tester.pumpAndSettle();
    expect(find.text('Ayesha'), findsNothing);

    expect(repo.reads, isNotEmpty);
    expect(repo.reads, everyElement(patientB));
  });

  testWidgets('a memory added for B is saved under B, not A', (tester) async {
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_app(NewMemoryScreen(
      patientId: patientB,
      memoryRepository: repo,
    )));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byType(TextField).first,
      'First day at school',
    );
    await tester.tap(find.text('Save memory'));
    await tester.pumpAndSettle();

    expect(repo.writes, [patientB]);
    expect(repo.store[patientB]!.single.title, 'First day at school');
    expect(repo.store[patientA]!.map((m) => m.title), ['Wedding in Lahore']);
  });

  test('recall prompts and relationship graphs are not shared between '
      'screens/patients', () {
    expect(identical(RecallPromptService(), RecallPromptService()), isFalse);
    expect(
      identical(RelationshipGraphService(), RelationshipGraphService()),
      isFalse,
    );
  });
}
