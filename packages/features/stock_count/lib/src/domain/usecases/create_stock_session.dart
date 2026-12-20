import 'package:architecture/architecture.dart';
import 'package:injectable/injectable.dart';

import '../entities/stock_count_session.dart';
import '../entities/stock_count_settings.dart';
import '../repositories/stock_count_repository.dart';

@injectable
class CreateStockSessionUseCase
    extends UseCase<CreateStockSessionInput, StockCountSession> {
  const CreateStockSessionUseCase(this._repository);

  final StockCountRepository _repository;

  @override
  Future<Result<StockCountSession>> call(CreateStockSessionInput param) {
    final title = param.title.trim();
    final warehouse = param.warehouseName.trim();
    if (title.isEmpty) {
      return Future.value(
        const Err(ValidationFailure('Session title cannot be empty')),
      );
    }
    if (warehouse.isEmpty) {
      return Future.value(
        const Err(ValidationFailure('Warehouse name cannot be empty')),
      );
    }
    final settings = StockCountSettings.current;
    final effectiveBlind = param.isBlindCount || settings.defaultBlindCountMode;
    final effectivePinHash = param.lockPinHash ?? settings.supervisorPinHash;
    return runGuarded(
      () => _repository.createSession(
        CreateStockSessionInput(
          title: title,
          warehouseName: warehouse,
          isBlindCount: effectiveBlind,
          lockPinHash: effectivePinHash,
        ),
      ),
    );
  }
}
