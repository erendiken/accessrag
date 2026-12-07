package io.github.erendiken.accessrag;

import org.springframework.boot.SpringApplication;

public class TestAccessragCoreApplication {

	public static void main(String[] args) {
		SpringApplication.from(AccessragCoreApplication::main).with(TestcontainersConfiguration.class).run(args);
	}

}
