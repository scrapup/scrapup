export class RedisCacheClient {
  constructor(private readonly url: string) {}

  async get<T>(key: string): Promise<T | null> {
    void key;
    return null;
  }

  async set<T>(key: string, value: T, ttlSeconds = 60): Promise<void> {
    void key;
    void value;
    void ttlSeconds;
  }
}
