import 'package:posfrontend/features/dashboard/domain/repositories/sale_bi_repository.dart';
import 'package:posfrontend/features/dashboard/presentation/viewmodels/bi_table_view_model.dart';

/// Loads the live Sale Intelligence rows, one page at a time.
class SaleBiViewModel extends BiTableViewModel {
  SaleBiViewModel({required SaleBiRepository repository})
    : super(
        repository: repository,
        errorPrefix: 'Failed to load sale intelligence',
      );
}
