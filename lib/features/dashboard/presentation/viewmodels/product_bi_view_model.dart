import 'package:posfrontend/features/dashboard/domain/repositories/product_bi_repository.dart';
import 'package:posfrontend/features/dashboard/presentation/viewmodels/bi_table_view_model.dart';

/// Loads the live Product Intelligence rows, one page at a time.
class ProductBiViewModel extends BiTableViewModel {
  ProductBiViewModel({required ProductBiRepository repository})
    : super(
        repository: repository,
        errorPrefix: 'Failed to load product intelligence',
      );
}
