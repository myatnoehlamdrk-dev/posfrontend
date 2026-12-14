import 'package:posfrontend/features/dashboard/domain/repositories/date_bi_repository.dart';
import 'package:posfrontend/features/dashboard/presentation/viewmodels/bi_table_view_model.dart';

/// Loads the live Date Intelligence rows, one page at a time.
class DateBiViewModel extends BiTableViewModel {
  DateBiViewModel({required DateBiRepository repository})
    : super(
        repository: repository,
        errorPrefix: 'Failed to load date intelligence',
      );
}
