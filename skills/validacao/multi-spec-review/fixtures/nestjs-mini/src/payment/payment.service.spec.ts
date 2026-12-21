import { Test } from '@nestjs/testing';
import { getRepositoryToken } from '@nestjs/typeorm';
import { CACHE_CLIENT } from '@cache/tokens';
import { PaymentEntity } from './payment.entity';
import { PaymentService, LoggerService } from './payment.service';

describe('PaymentService', () => {
  let service: PaymentService;

  const cacheMock = { get: jest.fn(), set: jest.fn() };
  const repositoryMock = { findOne: jest.fn() };
  const notificationsMock = { notify: jest.fn() };
  const queueMock = { enqueue: jest.fn() };

  beforeEach(async () => {
    const moduleRef = await Test.createTestingModule({
      providers: [
        PaymentService,
        LoggerService,
        { provide: CACHE_CLIENT, useValue: cacheMock },
        { provide: getRepositoryToken(PaymentEntity), useValue: repositoryMock },
        { provide: 'NOTIFICATION_GATEWAY', useValue: notificationsMock },
        { provide: 'dynamic:queue', useValue: queueMock },
      ],
    }).compile();

    service = moduleRef.get(PaymentService);
  });

  it('retorna status do cache quando presente', async () => {
    cacheMock.get.mockResolvedValue('approved');

    const result = await service.process({
      id: 'pay-1',
      amount: 100,
      currency: 'BRL',
      customerId: 'cust-1',
    });

    expect(result).toBe('approved');
    expect(repositoryMock.findOne).not.toHaveBeenCalled();
  });

  it('lanca erro quando pagamento nao existe', async () => {
    cacheMock.get.mockResolvedValue(null);
    repositoryMock.findOne.mockResolvedValue(null);

    await expect(
      service.process({ id: 'pay-2', amount: 50, currency: 'BRL', customerId: 'cust-2' }),
    ).rejects.toThrow('Payment pay-2 not found');
  });
});
