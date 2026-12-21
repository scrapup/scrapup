import { Module } from '@nestjs/common';
import { CACHE_CLIENT } from './tokens';
import { RedisCacheClient } from './redis-cache.client';

@Module({
  providers: [
    {
      provide: CACHE_CLIENT,
      useFactory: () => {
        return new RedisCacheClient(process.env.REDIS_URL ?? 'redis://localhost:6379');
      },
    },
  ],
  exports: [CACHE_CLIENT],
})
export class CacheModule {}
