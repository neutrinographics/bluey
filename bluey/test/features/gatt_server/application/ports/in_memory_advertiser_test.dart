import '../../../../fixtures/features/gatt_server/application/ports/advertiser_contract.dart';
import '../../../../fixtures/features/gatt_server/application/ports/in_memory_advertiser.dart';

void main() {
  advertiserContract('InMemoryAdvertiser', InMemoryAdvertiser.new);
}
