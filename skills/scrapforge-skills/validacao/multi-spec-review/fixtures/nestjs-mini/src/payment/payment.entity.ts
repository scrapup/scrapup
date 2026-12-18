export class PaymentEntity {
  id: string;
  amount: number;
  currency: string;
  customerId: string;
  status: string;
  createdAt: Date;
}
