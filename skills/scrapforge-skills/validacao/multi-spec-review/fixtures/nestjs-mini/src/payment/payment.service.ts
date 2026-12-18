import { Injectable, Inject } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { Repository } from 'typeorm';
import { CACHE_CLIENT } from '@cache/tokens';
import { RedisCacheClient } from '@cache/redis-cache.client';
import { PaymentDto, PaymentStatus } from '@shared/payment.dto';
import { PaymentEntity } from './payment.entity';

function buildToken(name: string): string {
  return `dynamic:${name}`;
}

export class LoggerService {
  log(message: string): void {
    void message;
  }
}

interface NotificationGateway {
  notify(event: string, payload: unknown): Promise<void>;
}

interface QueueClient {
  enqueue(jobName: string, payload: unknown): Promise<void>;
}

@Injectable()
export class PaymentService {
  constructor(
    @Inject(CACHE_CLIENT)
    private readonly cache: RedisCacheClient,
    @Inject('NOTIFICATION_GATEWAY')
    private readonly notifications: NotificationGateway,
    @InjectRepository(PaymentEntity)
    private readonly repository: Repository<PaymentEntity>,
    @Inject(buildToken('queue'))
    private readonly queue: QueueClient,
    private readonly logger: LoggerService,
  ) {}

  async process(dto: PaymentDto): Promise<PaymentStatus> {
    const cached = await this.cache.get<PaymentStatus>(`payment:${dto.id}`);
    if (cached) {
      return cached;
    }

    const entity = await this.repository.findOne({ where: { id: dto.id } });
    if (!entity) {
      throw new Error(`Payment ${dto.id} not found`);
    }

    const helper = await import('./lazy-helper');
    const currency = helper.normalizeCurrency(dto.currency);
    this.logger.log(`Processing payment ${dto.id} in ${currency}`);

    await this.queue.enqueue('settle-payment', { id: dto.id });
    await this.notifications.notify('payment.processed', { id: dto.id });
    await this.cache.set(`payment:${dto.id}`, 'approved');

    return 'approved';
  }
}
