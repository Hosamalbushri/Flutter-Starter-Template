import 'package:objectbox/objectbox.dart';

/// Durable, invisible row staging used by imports before their final commit.
///
/// Each row is committed independently in bounded batches. Feature records are
/// only modified in the final ObjectBox write transaction, so a process crash
/// during parse or staging cannot leave partially imported domain data.
@Entity()
class ImportStagedRowEntity {
  ImportStagedRowEntity({
    this.id = 0,
    required this.jobId,
    required this.sequence,
    required this.rowJson,
  });

  @Id()
  int id;

  @Index()
  String jobId;

  int sequence;

  String rowJson;
}
