export interface PaymentDto {
  id: string;
  amount: number;
  currency: string;
  customerId: string;
}

export type PaymentStatus = 'pending' | 'approved' | 'rejected' | 'refunded';
